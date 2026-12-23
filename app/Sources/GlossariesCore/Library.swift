import Foundation

/// The glossaries the panel shows, while the files behind them come, change and go.
/// A change counts once the file has stayed the same for a moment, so a half-written one never takes the place of a good one.
public struct Library: Sendable {
    public private(set) var glossaries: [Glossary] = []
    public private(set) var folder = FolderContents.Folder.unread
    /// There is no glossary, but for a while now there are files that may have been meant as one.
    public private(set) var hasStrays = false

    /// How long a file must stay the same, in seconds.
    private let settle: Double
    /// How long a good version stays when its file no longer reads as a glossary.
    private let patience: Double
    private var waiting: [String: Change] = [:]
    /// When the strays count. Until then your agent may still be writing them.
    private var straysDue: Double?

    private struct Change {
        /// Nil when it is gone, or not finished.
        let glossary: Glossary?
        let isUnfinished: Bool
        /// When it counts, if nothing changes until then.
        var due: Double
    }

    public init(settle: Double, patience: Double) {
        (self.settle, self.patience) = (settle, patience)
    }

    /// When to look at the folder again, even if macOS reports nothing new.
    var nextLook: Double? { (waiting.values.map(\.due) + [straysDue].compactMap { $0 }).min() }

    /// Takes over what changed for long enough. The first time that is everything, so starting the app never waits.
    /// - Returns: the renamed ones, from their old id to their new one.
    mutating func take(_ contents: FolderContents, at now: Double) -> [String: String] {
        guard folder != .unread else {
            (glossaries, folder, hasStrays) = (contents.glossaries, contents.folder, contents.hasStrays)
            return [:]
        }
        takeStrays(contents.hasStrays, at: now)
        let found = Dictionary(contents.glossaries.map { ($0.id, $0) }) { first, _ in first }
        let old = Dictionary(glossaries.map { ($0.id, $0) }) { first, _ in first }
        var shown = old
        // What cannot be read now keeps its good version.
        waiting = waiting.filter { found[$0.key] != old[$0.key] && !contents.isClosed($0.key) }
        for (id, glossary) in found where glossary != old[id] {
            if isDue(id, glossary, at: now) { shown[id] = glossary }
        }
        // After the new ones, so a renamed file can be told from a deleted one.
        var gone: [Glossary] = []
        for (id, glossary) in old where found[id] == nil && !contents.isClosed(id) {
            guard isDue(id, nil, isUnfinished: contents.unfinished.contains(id), at: now) else { continue }
            if let twin = waiting.values.first(where: { $0.glossary?.terms == glossary.terms }) {
                waiting[id] = Change(glossary: nil, isUnfinished: false, due: twin.due)
            } else {
                shown[id] = nil
                gone.append(glossary)
            }
        }
        glossaries = shown.values.sorted(by: Glossary.isBefore)
        // A folder that is back does not count as empty while its glossaries wait.
        if contents.folder != .found || !glossaries.isEmpty || waiting.isEmpty { folder = contents.folder }
        return gone.reduce(into: [:]) { renamed, glossary in
            let twins = glossaries.filter { $0.terms == glossary.terms }
            if twins.count == 1 { renamed[glossary.id] = twins[0].id }
        }
    }

    private mutating func takeStrays(_ areThere: Bool, at now: Double) {
        guard areThere, !hasStrays else { (hasStrays, straysDue) = (areThere, nil); return }
        let due = straysDue ?? now + patience
        (hasStrays, straysDue) = now >= due ? (true, nil) : (false, due)
    }

    private mutating func isDue(_ id: String, _ glossary: Glossary?, isUnfinished: Bool = false, at now: Double) -> Bool {
        if let change = waiting[id], change.glossary == glossary, change.isUnfinished == isUnfinished {
            if now >= change.due { waiting[id] = nil }
        } else {
            waiting[id] = Change(glossary: glossary, isUnfinished: isUnfinished, due: now + (isUnfinished ? patience : settle))
        }
        return waiting[id] == nil
    }
}
