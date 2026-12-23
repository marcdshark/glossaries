import Foundation

/// What is in the folder right now. Only reads.
public struct FolderContents: Sendable {
    public enum Folder: Sendable {
        /// Nobody looked yet.
        case unread
        case found
        case missing
        /// You, or macOS for you, did not allow this app to open it.
        case refused
        /// It is there, but opening it failed. A network disk can do that.
        case failed
    }

    /// Every glossary at `<folder>/<area>/<domain>.md`, by area and file name.
    public private(set) var glossaries: [Glossary] = []
    public private(set) var folder = Folder.found
    /// Files that are there but do not read as a glossary, maybe because someone is still writing them.
    private(set) var unfinished: Set<String> = []
    /// Areas and files that are there but could not be opened.
    private var closed: Set<String> = []
    /// What to watch: the folder, and whatever links in it lead to. As macOS spells them, without links and in the right upper and lower case.
    private(set) var places: Set<String>

    /// A file with more bytes than this is no glossary. Ours stay below 10,000.
    private static let mostBytes = 1_000_000

    public init(of folder: URL) {
        places = [Self.place(of: folder)]
        let areas: [URL]
        do { areas = try Self.visibleItems(in: folder) } catch {
            self.folder = Self.reason(for: error)
            return
        }
        for area in areas {
            follow(area)
            for file in files(in: area) {
                let domain = file.deletingPathExtension().lastPathComponent
                guard file.pathExtension.lowercased() == "md", domain.lowercased() != "readme" else { continue }
                follow(file)
                read(file, as: area.lastPathComponent + "/" + domain)
            }
        }
        glossaries.sort(by: Glossary.isBefore)
    }

    /// Whether this glossary may still be there, although it cannot be read now.
    func isClosed(_ id: String) -> Bool {
        folder == .refused || folder == .failed || closed.contains(id) || closed.contains { id.hasPrefix($0 + "/") }
    }

    private mutating func files(in area: URL) -> [URL] {
        do { return try Self.visibleItems(in: area) } catch {
            if Self.reason(for: error) != .missing { closed.insert(area.lastPathComponent) }
            return []
        }
    }

    private mutating func read(_ file: URL, as id: String) {
        let file = file.resolvingSymlinksInPath()
        do {
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            // Reading anything but a regular file could wait forever.
            if values.isRegularFile == true, values.fileSize ?? 0 <= Self.mostBytes,
                let text = String(data: try Data(contentsOf: file), encoding: .utf8), let glossary = Glossary(id: id, text: text) {
                glossaries.append(glossary)
            } else {
                unfinished.insert(id)
            }
        } catch {
            if Self.reason(for: error) != .missing { closed.insert(id) }
        }
    }

    private static func reason(for error: Error) -> Folder {
        let cause = (error as NSError).underlyingErrors.first.map { $0 as NSError } ?? error as NSError
        guard cause.domain == NSPOSIXErrorDomain, let code = POSIXErrorCode(rawValue: Int32(cause.code)) else {
            return (error as? CocoaError)?.code == .fileReadNoSuchFile ? .missing : .failed
        }
        return switch code {
        case .ENOENT, .ENOTDIR: .missing
        case .EACCES, .EPERM: .refused
        default: .failed
        }
    }

    private mutating func follow(_ item: URL) {
        let isLink = try? item.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink
        if isLink == true { places.insert(Self.place(of: item)) }
    }

    /// For what is not there: the first part of the path that is missing, because macOS reports when that appears.
    private static func place(of item: URL) -> String {
        func path(_ item: URL) -> String? { try? item.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath }
        var item = item.resolvingSymlinksInPath()
        if let path = path(item) { return path }
        while item.path != "/" {
            let parent = item.deletingLastPathComponent()
            if let path = path(parent) { return path + "/" + item.lastPathComponent }
            item = parent
        }
        return item.path
    }

    private static func visibleItems(in folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(
            at: folder.resolvingSymlinksInPath(), includingPropertiesForKeys: [.isSymbolicLinkKey], options: .skipsHiddenFiles)
    }
}

extension Glossary {
    static func isBefore(_ one: Glossary, _ other: Glossary) -> Bool { (one.area, one.id) < (other.area, other.id) }
}
