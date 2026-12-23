import Foundation

/// What the app put in one folder, so it can tell what you changed. Kept outside that folder.
struct Record: Codable {
    struct Entry: Codable, Equatable {
        /// The fingerprint of the version the app put there.
        var hash: String
        /// Where it is in your folder. Differs from its id once we moved it in the repo, because yours stays where it is.
        var place: String
    }

    let id: UUID
    /// By the id a glossary has in our repo. Stays when you delete the file, so it does not come back.
    var files: [String: Entry]
    /// What the app was about to write. Only there if it quit halfway.
    var pending: [String: Entry] = [:]
    /// The fingerprints in our repo when the app looked last.
    var latest: [String: String]
    var checked: Date

    init(files: [String: Data], at date: Date) {
        id = UUID()
        latest = files.mapValues(\.gitHash)
        self.files = latest.reduce(into: [:]) { $0[$1.key] = Entry(hash: $1.value, place: $1.key) }
        checked = date
    }

    /// Nil for a folder the app did not make.
    init?(of folder: URL, in records: URL) {
        guard let id = Self.mark(on: folder), let data = try? Data(contentsOf: Self.file(id, in: records)),
              let record = try? JSONDecoder().decode(Record.self, from: data) else { return nil }
        self = record
        for (id, entry) in pending where Spot(entry.place, in: folder) == .file(hash: entry.hash) { files[id] = entry }
        pending = [:]
    }

    func save(in records: URL) throws {
        try FileManager.default.createDirectory(at: records, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Self.file(id, in: records), options: .atomic)
    }

    private static func file(_ id: UUID, in records: URL) -> URL { records.appending(path: id.uuidString + ".json") }

    // MARK: The folder carries a hidden mark that goes with it when you move or rename it. One you made yourself never has it.

    private static let markName = "dev.glossaries.folder"

    func mark(_ folder: URL) throws {
        let text = Array(id.uuidString.utf8)
        if setxattr(folder.path, Self.markName, text, text.count, 0, 0) != 0 { throw POSIXError.last }
    }

    private static func mark(on folder: URL) -> UUID? {
        var text = [UInt8](repeating: 0, count: 36)
        guard getxattr(folder.path, markName, &text, text.count, 0, 0) == text.count else { return nil }
        return UUID(uuidString: String(decoding: text, as: UTF8.self))
    }
}

/// What is now at a place in your folder.
enum Spot: Equatable {
    case free
    case file(hash: String)
    /// Something the app must not touch: a link, a locked file, or one it cannot read.
    case taken

    init(_ place: String, in folder: URL) {
        let file = folder.appending(path: place + ".md")
        func attributes(_ url: URL) throws -> [FileAttributeKey: Any] { try FileManager.default.attributesOfItem(atPath: url.path) }
        do {
            guard try attributes(file.deletingLastPathComponent())[.type] as? FileAttributeType == .typeDirectory else { self = .taken; return }
            let found = try attributes(file)
            guard found[.type] as? FileAttributeType == .typeRegular, found[.immutable] as? Bool != true,
                  found[.size] as? Int ?? 0 <= FolderContents.mostBytes else { self = .taken; return }
            self = .file(hash: try Data(contentsOf: file).gitHash)
        } catch {
            self = (error as? CocoaError)?.code == .fileReadNoSuchFile ? .free : .taken
        }
    }
}

extension POSIXError {
    static var last: POSIXError { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
}
