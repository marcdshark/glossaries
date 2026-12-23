import Foundation

/// What is in the folder right now. Only reads.
public struct FolderContents: Sendable {
    /// Every glossary at `<folder>/<area>/<domain>.md`, by area and file name.
    public private(set) var glossaries: [Glossary] = []
    /// Files that are there but do not read as a glossary, maybe because someone is still writing them.
    private(set) var unfinished: Set<String> = []
    /// There is no folder here, or it cannot be opened.
    public private(set) var isMissing = false
    /// What to watch: the folder, and whatever links in it lead to. As macOS spells them, without links and in the right upper and lower case.
    private(set) var places: Set<String>

    public init(of folder: URL) {
        places = [Self.place(of: folder)]
        guard let areas = Self.visibleItems(in: folder) else {
            isMissing = true
            return
        }
        for area in areas {
            follow(area)
            for file in Self.visibleItems(in: area) ?? [] {
                let domain = file.deletingPathExtension().lastPathComponent
                guard file.pathExtension.lowercased() == "md", domain.lowercased() != "readme" else { continue }
                follow(file)
                let id = area.lastPathComponent + "/" + domain
                if let text = try? String(contentsOf: file, encoding: .utf8), let glossary = Glossary(id: id, text: text) {
                    glossaries.append(glossary)
                } else {
                    unfinished.insert(id)
                }
            }
        }
        glossaries.sort(by: Glossary.isBefore)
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

    /// Nil when there is no such folder.
    private static func visibleItems(in folder: URL) -> [URL]? {
        try? FileManager.default.contentsOfDirectory(
            at: folder.resolvingSymlinksInPath(), includingPropertiesForKeys: [.isSymbolicLinkKey], options: .skipsHiddenFiles)
    }
}

extension Glossary {
    static func isBefore(_ one: Glossary, _ other: Glossary) -> Bool { (one.area, one.id) < (other.area, other.id) }
}
