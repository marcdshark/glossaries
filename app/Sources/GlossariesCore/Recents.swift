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
}
