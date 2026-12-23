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
    /// Could not be written, while others could.
    public var failed: [String] = []
    /// What you saved in the last moment and could not be put back, and where that is now.
    public var aside: [URL] = []
}

public struct Installed: Equatable, Sendable {
    public let folder: URL
    public let count: Int

    public init(folder: URL, count: Int) { (self.folder, self.count) = (folder, count) }
}

/// Puts our glossaries in a folder of your own, and keeps them fresh there. Only touches what it wrote itself.
public actor OurGlossaries {
    private let repo: OurRepo
    private let records: URL
    private let trade: Trade
    private var installing: Task<Installed, Error>?
    /// The ids of what it added and updated since the app started.
    public private(set) var written: Set<String> = []

    /// - Parameter records: where to remember what it wrote. Not in the folder with the glossaries.
    public init(repo: OurRepo, records: URL) { self.init(repo: repo, records: records, trade: Self.trade) }

    init(repo: OurRepo, records: URL, trade: @escaping Trade) { (self.repo, self.records, self.trade) = (repo, records, trade) }

    // MARK: Installing

    /// Makes a new folder with all of them, or nothing at all. If there is anything at `place`, it takes the next free name.
    /// A second click gets the same folder, unless you stopped the first.
    public func install(at place: URL, now: Date = .now) async throws -> Installed {
        let running = installing.flatMap { $0.isCancelled ? nil : $0 }
        let task = running ?? Task {
            do {
                let files = try await repo.files()
                try Task.checkCancellation()
                return try put(files, at: place, now: now)
            } catch { throw Trouble(error) }
        }
        installing = task
        defer { if installing == task { installing = nil } }
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    private func put(_ files: [String: Data], at place: URL, now: Date) throws -> Installed {
        let workshop = try Self.workshop(for: place.deletingLastPathComponent())
        defer { try? FileManager.default.removeItem(at: workshop) }
        let folder = workshop.appending(path: place.lastPathComponent)
        var record = Record(files: files, at: now)
        for (id, data) in files { try Self.write(data, to: folder.appending(path: id + ".md")) }
        try record.mark(folder)
        record.isAt(folder)
        let free = try FreeName.first(for: place) { free in
            // Before the folder is there. A record without a folder does no harm.
            record.path = free.path
            try record.save(in: records)
            return try Self.move(folder, to: free)
        }
        written.formUnion(files.keys)
        return Installed(folder: free, count: files.count)
    }

    // MARK: One folder for ours and your own

    /// Makes a new, empty folder for the ones you make yourself.
    public nonisolated func makeFolder(at place: URL) throws -> URL {
        let folder = try FreeName.makeFolder(at: place)
        var record = Record(files: [:], at: .now)
        record.isAt(folder)
        // Without these it is still a good folder, but ours would go in another one.
        try? record.save(in: records)
        try? record.mark(folder)
        return folder
    }

    /// Adds ours to a folder that `makeFolder` made.
    /// - Returns: nil for any other folder. That stays as it is.
    public func install(in folder: URL) async throws -> Outcome? {
        guard Record(of: folder.resolvingSymlinksInPath(), in: records)?.hasNoneOfOurs == true else { return nil }
        return try await update(folder)
    }

    // MARK: Looking for new ones

    /// Nil for a folder without ours. For that it never goes online.
    /// - Parameter age: asks the repo when the last time is this many seconds ago. If that fails, it goes by what it knew.
    public func news(in folder: URL, checkAfter age: Double, now: Date = .now) async -> News? {
        guard let known = Record(of: folder.resolvingSymlinksInPath(), in: records), !known.isForYourOwn else { return nil }
        // A clock that was wrong can put the last time in the future.
        let latest = abs(now.timeIntervalSince(known.checked)) >= age ? try? await repo.hashes() : nil
        // Read again, because a click may have changed it in the meantime.
        let folder = folder.resolvingSymlinksInPath()
        guard var record = Record(of: folder, in: records) else { return nil }
        if let latest { record.saw(latest, at: now) }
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
        record.saw(files.mapValues(\.gitHash), at: now)
        var plan = Plan(for: record.latest, &record, in: folder)

        let workshop = try Self.workshop(for: folder)
        var aside: [URL] = []
        defer { if aside.isEmpty { try? FileManager.default.removeItem(at: workshop) } }
        func ready(_ id: String) -> URL { workshop.appending(path: id + ".md") }
        for id in plan.add + plan.update { try Self.write(files[id]!, to: ready(id)) }
        // If the app quits after this, it finds out later which ones it had done.
        record.replacing = plan.update
        try record.save(in: records)

        var done: Set<String> = [], failed: [String] = [], failure: Error?
        for id in plan.add + plan.update {
            let old = record.files[id], place = folder.appending(path: (old?.place ?? id) + ".md")
            do {
                let result: Swap = if let old {
                    try Self.swap(ready(id), with: place, ifStill: old.earlier.union([old.hash]), trade)
                } else {
                    try Self.add(ready(id), at: place) ? .done : .kept
                }
                switch result {
                case .done: done.insert(id)
                case .kept: plan.kept.append(id)
                case .aside(let file): aside.append(file)
                }
            } catch {
                failed.append(id)
                failure = failure ?? error
            }
        }
        for id in done { record.wrote(record.latest[id]!, for: id) }
        written.formUnion(done)
        record.replacing = []
        // If this fails, it finds out later as well.
        try? record.save(in: records)
        if let failure, done.isEmpty, aside.isEmpty { throw failure }

        func names(_ ids: [String]) -> [String] {
            ids.map { Glossary(id: $0, text: String(decoding: files[$0]!, as: UTF8.self))?.name ?? $0 }
        }
        return Outcome(
            added: names(plan.add.filter(done.contains)), updated: names(plan.update.filter(done.contains)),
            kept: names(plan.kept), gone: names(plan.gone), failed: names(failed), aside: aside)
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

    /// Puts each of the two files in the place of the other, in one step.
    typealias Trade = @Sendable (URL, URL) throws -> Void
    static let trade: Trade = {
        if renamex_np($0.path, $1.path, UInt32(RENAME_SWAP)) != 0 { throw POSIXError.last }
    }

    enum Swap: Equatable {
        case done
        case kept
        /// Yours could not go back, and is here now.
        case aside(URL)
    }

    /// Trades the two files, and trades them back unless the old one is certainly ours. You may have saved it in the last moment.
    static func swap(_ new: URL, with old: URL, ifStill hashes: Set<String>, _ trade: Trade) throws -> Swap {
        // Your tags and comments on the file, and who may read it.
        copyfile(old.path, new.path, nil, copyfile_flags_t(COPYFILE_XATTR | COPYFILE_ACL))
        let mode = try FileManager.default.attributesOfItem(atPath: old.path)[.posixPermissions] ?? 0o644
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: new.path)
        do { try trade(new, old) } catch POSIXError.ENOTSUP { return try replace(old, with: new, ifStill: hashes) }
        if isOurs(new, hashes) { return .done }
        do { try trade(new, old) } catch { return .aside(new) }
        return .kept
    }

    /// The same in two steps, for a disk that cannot trade, such as many external ones.
    private static func replace(_ old: URL, with new: URL, ifStill hashes: Set<String>) throws -> Swap {
        let aside = new.appendingPathExtension("old")
        guard try move(old, to: aside) else { return .kept }
        let isOurs = isOurs(aside, hashes)
        if isOurs, (try? move(new, to: old)) == true { return .done }
        let isBack = (try? move(aside, to: old)) == true
        return isBack || isOurs ? .kept : .aside(aside)
    }

    private static func isOurs(_ file: URL, _ hashes: Set<String>) -> Bool {
        if case .file(let hash) = Spot(file) { hashes.contains(hash) } else { false }
    }
}

/// What to do with each of our glossaries, by id. Looks at your folder and changes nothing in it.
struct Plan {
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
            switch Spot(known?.place ?? id, in: folder) {
            case .file(hash): record.wrote(hash, for: id)
            case .file(let now) where known?.isOurs(now) == true: update.append(id)
            // You changed or deleted it, and there is nothing newer.
            case _ where known?.hash == hash: break
            case .free where known == nil: add.append(id)
            case .free: gone.append(id)
            default: kept.append(id)
            }
        }
    }
}
