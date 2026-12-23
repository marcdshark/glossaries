import Foundation

/// How many glossaries the app can add, and how many it can update.
public struct News: Equatable, Sendable {
    public let new: Int
    public let updated: Int
}

/// What getting the latest did, by the names of the glossaries.
public struct Outcome: Equatable, Sendable {
    public var added: [String] = []
    public var updated: [String] = []
    /// Left alone, because you changed them or made your own.
    public var kept: [String] = []
    /// Left out, because you deleted or renamed them.
    public var gone: [String] = []
}

public struct Installed: Equatable, Sendable {
    public let folder: URL
    public let count: Int
}

/// Puts our glossaries in a folder of your own, and keeps them fresh there. Only touches what it wrote itself.
public actor OurGlossaries {
    private let repo: OurRepo
    private let records: URL
    private var installing: Task<Installed, Error>?

    /// - Parameter records: where to remember what it wrote. Not in the folder with the glossaries.
    public init(repo: OurRepo, records: URL) { (self.repo, self.records) = (repo, records) }

    // MARK: Installing

    /// Makes a new folder with all of them, or nothing at all. If there is anything at `place`, it takes the next free name.
    /// A second click gets the same folder.
    public func install(at place: URL, now: Date = .now) async throws -> Installed {
        let task = installing ?? Task {
            defer { installing = nil }
            do {
                let files = try await repo.files()
                try Task.checkCancellation()
                return try put(files, at: place, now: now)
            } catch { throw Trouble(error) }
        }
        installing = task
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    private func put(_ files: [String: Data], at place: URL, now: Date) throws -> Installed {
        let home = place.deletingLastPathComponent(), name = place.lastPathComponent
        let workshop = try Self.workshop(for: home)
        defer { try? FileManager.default.removeItem(at: workshop) }
        let folder = workshop.appending(path: name), record = Record(files: files, at: now)
        for (id, data) in files { try Self.write(data, to: folder.appending(path: id + ".md")) }
        try record.mark(folder)
        // Before the folder is there. A record without a folder does no harm.
        try record.save(in: records)
        for number in 1...999 {
            let free = home.appending(path: number == 1 ? name : "\(name) \(number)")
            if try Self.move(folder, to: free) { return Installed(folder: free, count: files.count) }
        }
        throw Trouble.noAccess
    }

    // MARK: Looking for new ones

    /// Nil for a folder the app did not make. For that it never goes online.
    /// - Parameter age: asks the repo when the last time is this many seconds ago. If that fails, it goes by what it knew.
    public func news(in folder: URL, checkAfter age: Double, now: Date = .now) async -> News? {
        guard let known = Record(of: folder.resolvingSymlinksInPath(), in: records) else { return nil }
        // A clock that was wrong can put the last time in the future.
        let latest = abs(now.timeIntervalSince(known.checked)) >= age ? try? await repo.hashes() : nil
        // Read again, because a click may have changed it in the meantime.
        let folder = folder.resolvingSymlinksInPath()
        guard var record = Record(of: folder, in: records) else { return nil }
        if let latest { (record.latest, record.checked) = (latest, now) }
        let plan = Plan(for: record.latest, &record, in: folder)
        try? record.save(in: records)
        return News(new: plan.add.count, updated: plan.update.count)
    }

    // MARK: Getting the latest

    /// Adds new ones and updates the ones you never touched. Everything is ready next to your folder before it changes one file in it.
    public func update(_ folder: URL, now: Date = .now) async throws -> Outcome {
        let folder = folder.resolvingSymlinksInPath()
        guard Record(of: folder, in: records) != nil else { throw Trouble.noAccess }
        do {
            let files = try await repo.files()
            try Task.checkCancellation()
            guard let record = Record(of: folder, in: records) else { throw Trouble.noAccess }
            return try update(folder, to: files, record, now: now)
        } catch { throw Trouble(error) }
    }

    private func update(_ folder: URL, to files: [String: Data], _ record: Record, now: Date) throws -> Outcome {
        var record = record
        (record.latest, record.checked) = (files.mapValues(\.gitHash), now)
        var plan = Plan(for: record.latest, &record, in: folder)

        let workshop = try Self.workshop(for: folder)
        defer { try? FileManager.default.removeItem(at: workshop) }
        func ready(_ id: String) -> URL { workshop.appending(path: id + ".md") }
        for id in plan.add + plan.update {
            try Self.write(files[id]!, to: ready(id))
            // If the app quits after this, it finds out later which ones it had done.
            record.pending[id] = .init(hash: record.latest[id]!, place: record.files[id]?.place ?? id)
        }
        try record.save(in: records)

        var done: Set<String> = [], failure: Error?
        for (id, entry) in record.pending {
            let place = folder.appending(path: entry.place + ".md")
            do {
                let isDone = if let old = record.files[id] {
                    try Self.swap(ready(id), with: place, ifStill: old.hash)
                } else {
                    try Self.add(ready(id), at: place)
                }
                if isDone { done.insert(id) } else { plan.kept.append(id) }
            } catch { failure = failure ?? error }
        }
        for id in done { record.files[id] = record.pending[id] }
        record.pending = [:]
        // If this fails, what is pending sorts it out later.
        try? record.save(in: records)
        if let failure { throw failure }

        func names(_ ids: [String]) -> [String] {
            ids.map { Glossary(id: $0, text: String(decoding: files[$0]!, as: UTF8.self))?.name ?? $0 }
        }
        return Outcome(
            added: names(plan.add.filter(done.contains)), updated: names(plan.update.filter(done.contains)),
            kept: names(plan.kept), gone: names(plan.gone))
    }

    // MARK: Files

    /// A place on the same disk to get everything ready, so putting it where it belongs is one step that cannot stop halfway.
    /// macOS cleans it up if the app quits.
    private static func workshop(for folder: URL) throws -> URL {
        try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
    }

    private static func write(_ data: Data, to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
    }

    /// - Returns: false when there is something already, whatever it is. That stays.
    private static func move(_ item: URL, to place: URL) throws -> Bool {
        if renamex_np(item.path, place.path, UInt32(RENAME_EXCL)) == 0 { return true }
        if errno == EEXIST { return false }
        guard errno == ENOTSUP else { throw POSIXError.last }
        // Not every external or network disk can promise this in one step.
        do { try FileManager.default.moveItem(at: item, to: place) } catch CocoaError.fileWriteFileExists { return false }
        return true
    }

    private static func add(_ new: URL, at place: URL) throws -> Bool {
        try FileManager.default.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        return try move(new, to: place)
    }

    /// Trades the two files in one step, and trades them back if you saved something in the last moment.
    static func swap(_ new: URL, with old: URL, ifStill hash: String) throws -> Bool {
        // Your tags and comments on the file.
        copyfile(old.path, new.path, nil, copyfile_flags_t(COPYFILE_XATTR | COPYFILE_ACL))
        guard renamex_np(new.path, old.path, UInt32(RENAME_SWAP)) == 0 else {
            guard errno == ENOTSUP else { throw POSIXError.last }
            return try replace(old, with: new, ifStill: hash)
        }
        if try Data(contentsOf: new).gitHash == hash { return true }
        guard renamex_np(new.path, old.path, UInt32(RENAME_SWAP)) == 0 else { throw POSIXError.last }
        return false
    }

    /// The same in two steps, for a disk that cannot trade, such as many external ones.
    static func replace(_ old: URL, with new: URL, ifStill hash: String) throws -> Bool {
        let aside = new.appendingPathExtension("old")
        guard try move(old, to: aside) else { return false }
        let isDone = (try? Data(contentsOf: aside).gitHash == hash && move(new, to: old)) == true
        if !isDone { _ = try move(aside, to: old) }
        return isDone
    }
}

/// What to do with each of our glossaries, by id. Looks at your folder and changes nothing in it.
private struct Plan {
    var add: [String] = []
    var update: [String] = []
    var kept: [String] = []
    var gone: [String] = []

    /// - Parameter record: learns which ones we moved, and which ones you already have.
    init(for latest: [String: String], _ record: inout Record, in folder: URL) {
        for (id, hash) in latest.sorted(by: { $0.key < $1.key }) {
            if record.files[id] == nil, let old = record.files.first(where: { latest[$0.key] == nil && $0.value.hash == hash })?.key {
                record.files[id] = record.files.removeValue(forKey: old)
            }
            let known = record.files[id]
            if known?.hash == hash { continue }
            switch (Spot(known?.place ?? id, in: folder), known) {
            case (.free, nil): add.append(id)
            case (.free, _): gone.append(id)
            case (.file(hash), _): record.files[id] = .init(hash: hash, place: known?.place ?? id)
            case (.file(let now), let known?) where now == known.hash: update.append(id)
            default: kept.append(id)
            }
        }
    }
}
