import CoreServices
import Foundation

/// Follows the folder with macOS's own file watching, and tells when the glossaries in it changed.
/// Works by path, so a folder that is not there yet, or that comes back, is picked up by itself.
public final class FolderWatch: @unchecked Sendable {
    /// What was there at the start.
    public let library: Library

    private let folder: URL
    /// Everything below happens here, so a slow disk never holds up the panel.
    private let queue = DispatchQueue(label: "FolderWatch", qos: .userInitiated)
    private var current: Library
    private var onChange: (@Sendable (Library, _ renamed: [String: String]) -> Void)?
    private var stream: FSEventStreamRef?
    private var places: Set<String>
    private var timer: DispatchWorkItem?

    /// How long macOS collects changes before it reports them, in seconds.
    private static let gather = 0.2

    /// Reads the folder once. For `settle` and `patience` see `Library`.
    public init(_ folder: URL, settle: Double, patience: Double) {
        self.folder = folder
        let contents = FolderContents(of: folder)
        library = Library(contents, settle: settle, patience: patience)
        (current, places) = (library, contents.places)
    }

    /// - Parameter onChange: called on a background queue, with the ids of renamed glossaries.
    public func start(onChange: @escaping @Sendable (Library, _ renamed: [String: String]) -> Void) {
        queue.async { [self] in
            self.onChange = onChange
            watch()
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
            // Again, for what changed just before the watching began.
            return look()
        }
        let renamed = current.take(contents, at: ProcessInfo.processInfo.systemUptime)
        if current.glossaries != old.glossaries || current.isMissing != old.isMissing { onChange?(current, renamed) }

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
            if zip(paths, UnsafeBufferPointer(start: flags, count: count)).contains(where: watch.matters) { watch.look() }
        }
        // Also reports a folder that appears, or that moves together with a folder above it.
        let flags = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot
        guard let stream = FSEventStreamCreate(nil, callback, &context, Array(places) as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), Self.gather, UInt32(flags)) else { return }
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)
        self.stream = stream
    }

    /// Leaves out what cannot be a glossary: hidden files, such as everything git does, and what lies deeper than a glossary can.
    private func matters(_ path: String, _ flags: FSEventStreamEventFlags) -> Bool {
        guard flags & UInt32(kFSEventStreamEventFlagRootChanged | kFSEventStreamEventFlagMustScanSubDirs) == 0 else { return true }
        let inside = places.filter { path.hasPrefix($0) }.map { path.dropFirst($0.count).split(separator: "/") }
        return inside.isEmpty || inside.contains { $0.count <= 2 && !$0.contains { $0.hasPrefix(".") } }
    }

    private func endStream() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}
