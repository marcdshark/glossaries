import Foundation

/// What the app put in one folder, so it can tell what you changed. Kept outside that folder.
struct Record: Codable {
    struct Entry: Codable, Equatable {
        /// The fingerprint of the version the app put there.
        var hash: String
        /// The ones before that. After you put back a backup, those are not yours either.
        var earlier: Set<String> = []
        /// Where it is in your folder. Differs from its id once we moved it in the repo, because yours stays where it is.
        var place: String

        func isOurs(_ hash: String) -> Bool { hash == self.hash || earlier.contains(hash) }
    }

    let id: UUID
    /// Where the folder was last, and its number on that disk. A copy has the same mark, but another number.
    var path = ""
    private var number = 0
    /// By the id a glossary has in our repo. Stays when you delete the file, so it does not come back.
    var files: [String: Entry]
    /// What the app was about to update. Only there if it quit halfway.
    var replacing: [String] = []
    /// The fingerprints in our repo when the app looked last. Empty as long as you did not ask for ours.
    var latest: [String: String]
    var checked: Date
    /// It was lost or damaged, and the app has not looked in our repo since.
    private var isLost = false

    /// The app made the folder, and it never had one of ours in it.
    var hasNoneOfOurs: Bool { files.isEmpty && !isLost }
    /// You only wanted a folder for your own, so there is nothing to check.
    var isForYourOwn: Bool { hasNoneOfOurs && latest.isEmpty }

    init(files: [String: Data], at date: Date) {
        id = UUID()
        latest = files.mapValues(\.gitHash)
        self.files = latest.reduce(into: [:]) { $0[$1.key] = Entry(hash: $1.value, place: $1.key) }
        checked = date
    }

    /// For a folder with a mark and no record, because that got lost or damaged.
    private init(lost id: UUID) { (self.id, files, latest, checked, isLost) = (id, [:], [:], .distantPast, true) }

    /// Nil for a folder that is yours: the app did not make it, it is a copy, or it may be one and is in a git repo.
    init?(of folder: URL, in records: URL) {
        guard let id = Self.mark(on: folder) else { return nil }
        self = (try? JSONDecoder().decode(Record.self, from: Data(contentsOf: Self.file(id, in: records)))) ?? Record(lost: id)
        guard id == self.id, isOriginal(folder) ?? !Self.isInGit(folder) else { return nil }
        isAt(folder)
        // If the app quit between the two steps of `replace`, the file is gone, and not because you deleted it.
        for id in replacing where Spot(files[id]?.place ?? id, in: folder) == .free { files[id] = nil }
        replacing = []
        // If it quit halfway, learns which ones it had done.
        _ = Plan(for: latest, &self, in: folder)
    }

    /// What is in our repo now. After the record was lost, it counts what is the same as ours, and the rest as yours.
    mutating func saw(_ latest: [String: String], at date: Date) {
        if isLost { for (id, hash) in latest { wrote(hash, for: id) } }
        isLost = false
        (self.latest, checked) = (latest, date)
    }

    mutating func wrote(_ hash: String, for id: String) {
        var entry = files[id] ?? Entry(hash: hash, place: id)
        if entry.hash != hash { entry.earlier.insert(entry.hash) }
        entry.hash = hash
        files[id] = entry
    }

    func save(in records: URL) throws {
        try FileManager.default.createDirectory(at: records, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Self.file(id, in: records), options: .atomic)
    }

    private static func file(_ id: UUID, in records: URL) -> URL { records.appending(path: id.uuidString + ".json") }

    // MARK: Which folder it is

    private static func numbers(_ path: String) -> (disk: Int, file: Int)? {
        guard let found = try? FileManager.default.attributesOfItem(atPath: path),
              let disk = found[.systemNumber] as? Int, let file = found[.systemFileNumber] as? Int else { return nil }
        return (disk, file)
    }

    /// False for a copy: the one the app made is still where it was.
    /// Nil when that one is gone. Then this is that one after a move, a backup you put back, or a copy after all.
    private func isOriginal(_ folder: URL) -> Bool? {
        guard let there = Self.numbers(path), there.file == number, let here = Self.numbers(folder.path) else { return nil }
        return there == here
    }

    mutating func isAt(_ folder: URL) { (path, number) = (folder.path, Self.numbers(folder.path)?.file ?? 0) }

    private static func isInGit(_ folder: URL) -> Bool {
        sequence(first: folder) { $0.path == "/" ? nil : $0.deletingLastPathComponent() }
            .contains { FileManager.default.fileExists(atPath: $0.appending(path: ".git").path) }
    }

    // The folder carries a hidden mark that goes with it when you move, rename or copy it. One you made yourself never has it.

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
    /// Something the app must not touch: a link, a locked or read-only file, or one it cannot read.
    case taken

    init(_ place: String, in folder: URL) { self.init(folder.appending(path: place + ".md")) }

    init(_ file: URL) {
        func attributes(_ url: URL) throws -> [FileAttributeKey: Any] { try FileManager.default.attributesOfItem(atPath: url.path) }
        do {
            guard try attributes(file.deletingLastPathComponent())[.type] as? FileAttributeType == .typeDirectory else { self = .taken; return }
            let found = try attributes(file)
            guard found[.type] as? FileAttributeType == .typeRegular, found[.immutable] as? Bool != true,
                  (found[.posixPermissions] as? Int ?? 0) & 0o200 != 0,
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
