/// The glossaries you used recently, shown in a row.
public struct Recents: Equatable, Sendable {
    /// The order they are shown in. A new one comes first; one that is already there stays put, so nothing moves under your mouse.
    public private(set) var row: [String]
    /// The same ones, last used first.
    public private(set) var used: [String]

    public init(row: [String] = [], used: [String] = []) {
        self.row = row.filter(used.contains)
        self.used = used.filter(row.contains)
    }

    public var last: String? { used.first }

    /// - Parameter most: how many the row holds. The one you did not use for the longest time makes room.
    public mutating func use(_ id: String, most: Int) {
        used.removeAll { $0 == id }
        used = Array(([id] + used).prefix(most))
        if !row.contains(id) { row.insert(id, at: 0) }
        row = row.filter(used.contains)
    }

    /// One you did not open yet, for while you are reading another. That one stays the last you used.
    public mutating func add(_ id: String, most: Int) {
        guard !row.contains(id) else { return }
        used = Array((used.prefix(1) + [id] + used.dropFirst()).prefix(most))
        row = ([id] + row).filter(used.contains)
    }

    /// Renamed glossaries keep their place.
    /// - Parameter renamed: from the old id to the new one.
    public mutating func follow(_ renamed: [String: String]) {
        func follow(_ ids: [String]) -> [String] {
            ids.reduce(into: []) { new, id in
                let id = renamed[id] ?? id
                if !new.contains(id) { new.append(id) }
            }
        }
        (row, used) = (follow(row), follow(used))
    }
}

/// What the panel shows. The full list comes first, then the row of recent glossaries.
public enum Page: Hashable, Sendable {
    case list
    case glossary(String)

    /// The next one, or with -1 the previous one. Nil past either end.
    public func moved(by step: Int, in row: [String]) -> Page? {
        let pages = [.list] + row.map(Page.glossary)
        let place = (pages.firstIndex(of: self) ?? 0) + step
        return pages.indices.contains(place) ? pages[place] : nil
    }

    /// Where you are after the files changed. A deleted glossary leads to the full list.
    /// Without any glossaries there is no list either, and you stay, for when they come back.
    /// - Parameter last: what you were reading before every glossary was gone. You go back there as soon as it is.
    public func after(renamed: [String: String], in glossaries: [Glossary], backTo last: String? = nil) -> Page {
        if let last, glossaries.contains(where: { $0.id == last }) { return .glossary(last) }
        guard case .glossary(let id) = self else { return self }
        let new = renamed[id] ?? id
        return glossaries.isEmpty || glossaries.contains { $0.id == new } ? .glossary(new) : .list
    }
}
