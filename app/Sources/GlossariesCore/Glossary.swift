import Foundation

public struct Term: Equatable, Sendable {
    public let name: String
    public let explanation: String
}

public struct Glossary: Identifiable, Equatable, Sendable {
    /// `<area>/<domain>`, the file's place in the folder without `.md`.
    public let id: String
    public let name: String
    public let terms: [Term]

    public var area: String { String(id.prefix { $0 != "/" }) }

    /// Nil when the text is not a glossary. Lines that do not fit are skipped.
    init?(id: String, text: String) {
        let lines = text.split(whereSeparator: \.isNewline)
        guard let first = lines.first, first.hasPrefix("# ") else { return nil }
        let name = first.dropFirst(2).trimmingCharacters(in: .whitespaces)
        let terms = lines.dropFirst().compactMap { line -> Term? in
            guard line.hasPrefix("- "), let colon = line.firstRange(of: ": ") else { return nil }
            let name = line[..<colon.lowerBound].dropFirst(2).trimmingCharacters(in: .whitespaces)
            let explanation = line[colon.upperBound...].trimmingCharacters(in: .whitespaces)
            return name.isEmpty || explanation.isEmpty ? nil : Term(name: name, explanation: explanation)
        }
        guard !name.isEmpty, !terms.isEmpty else { return nil }
        self.id = id
        self.name = name
        self.terms = terms
    }

    /// Every glossary at `<folder>/<area>/<domain>.md`, sorted by area and file name. Only reads.
    public static func read(folder: URL) -> [Glossary] {
        visibleItems(in: folder).flatMap { area in
            visibleItems(in: area).compactMap { file in
                let domain = file.deletingPathExtension().lastPathComponent
                guard file.pathExtension.lowercased() == "md", domain.lowercased() != "readme",
                      let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
                return Glossary(id: area.lastPathComponent + "/" + domain, text: text)
            }
        }
    }

    private static func visibleItems(in folder: URL) -> [URL] {
        let items = try? FileManager.default.contentsOfDirectory(
            at: folder.resolvingSymlinksInPath(), includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        return (items ?? []).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
