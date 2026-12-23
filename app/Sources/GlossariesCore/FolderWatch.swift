import CoreServices
import Foundation

/// Follows the folder with macOS's own file watching, and tells when the glossaries in it changed.
/// Works by path, so a folder that is not there yet, or that comes back, is picked up by itself.
public final class FolderWatch: @unchecked Sendable {
    private let folder: URL
    /// Everything below happens here, so a slow disk never holds up the panel.
    private let queue = DispatchQueue(label: "FolderWatch", qos: .userInitiated)
    private var current: Library
    private var onChange: (@Sendable (Library, _ renamed: [String: String]) -> Void)?
    private var stream: FSEventStreamRef?
    private var places: Set<String> = []
    private var timer: DispatchWorkItem?

    /// How long macOS collects changes before it reports them, in seconds.
    private static let gather = 0.2

    /// For `settle` and `patience` see `Library`.
    public init(_ folder: URL, settle: Double, patience: Double) {
        self.folder = folder
        current = Library(settle: settle, patience: patience)
    }

    /// The home folder, or one around it. Too much happens in there to follow.
    public static func isTooWide(_ folder: URL) -> Bool {
        let folder = folder.resolvingSymlinksInPath().pathComponents
        return URL.homeDirectory.resolvingSymlinksInPath().pathComponents.starts(with: folder)
    }

    /// - Parameter onChange: called on a background queue, with the ids of renamed glossaries. The first time when it has read the folder.
    public func start(onChange: @escaping @Sendable (Library, _ renamed: [String: String]) -> Void) {
        queue.async { [self] in
            self.onChange = onChange
            look()
        }
    }

    public func stop() {
        queue.async { [self] in
            onChange = nil
            timer?.cancel()
            endStream()
        }
    }

    /// Looks again and starts watching anew. For after sleep, a disk that came or went, and anything else macOS may not report.
    public func check() {
        queue.async { [self] in
            guard onChange != nil else { return }
            watch()
            look()
        }
    }

    private func look() {
        let contents = FolderContents(of: folder), old = current
        if contents.places != places {
            places = contents.places
            watch()
            // Again after this, for what changed just before the watching began.
            queue.async { [self] in if onChange != nil { look() } }
        }
        let renamed = current.take(contents, at: ProcessInfo.processInfo.systemUptime)
        if current.glossaries != old.glossaries || current.folder != old.folder || current.hasStrays != old.hasStrays { onChange?(current, renamed) }

        timer?.cancel()
        timer = nil
        guard let next = current.nextLook else { return }
        let timer = DispatchWorkItem { [weak self] in self?.look() }
        self.timer = timer
        queue.asyncAfter(deadline: .now() + max(0, next - ProcessInfo.processInfo.systemUptime), execute: timer)
    }

    private func watch() {
        endStream()
        // The stream holds on to this object until it ends.
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passRetained(self).toOpaque(), retain: nil,
            release: { Unmanaged<FolderWatch>.fromOpaque($0!).release() }, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            let watch = Unmanaged<FolderWatch>.fromOpaque(info!).takeUnretainedValue()
            let paths = Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as? [String] ?? []
            let matters = zip(paths, UnsafeBufferPointer(start: flags, count: count)).contains { path, flags in
                flags & UInt32(kFSEventStreamEventFlagRootChanged | kFSEventStreamEventFlagMustScanSubDirs) != 0
                    || FolderWatch.matters(path, isFile: flags & UInt32(kFSEventStreamEventFlagItemIsFile) != 0, in: watch.places)
            }
            // Without any glossary, one that was saved too deep matters too.
            if matters || watch.current.glossaries.isEmpty && paths.contains(where: { $0.lowercased().hasSuffix(".md") }) { watch.look() }
        }
        // Also reports a folder that appears, or that moves together with a folder above it.
        let flags = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot
        guard let stream = FSEventStreamCreate(nil, callback, &context, Array(places) as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), Self.gather, UInt32(flags)) else { return }
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    /// Leaves out what cannot be an area or a glossary, so a busy folder costs nothing: hidden files, such as everything git does,
    /// other kinds of files, and what lies deeper.
    /// - Parameter isFile: false for a folder or a link.
    static func matters(_ path: String, isFile: Bool, in places: Set<String>) -> Bool {
        let inside = places.filter { path.hasPrefix($0) }.map { path.dropFirst($0.count).split(separator: "/") }
        return inside.isEmpty || inside.contains { parts in
            guard let last = parts.last else { return true }
            guard parts.count <= 2, !parts.contains(where: { $0.hasPrefix(".") }) else { return false }
            // An area can be a link. Then its glossaries lie directly in the place it leads to.
            return last.lowercased().hasSuffix(".md") || parts.count == 1 && !isFile
        }
    }

    private func endStream() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}
