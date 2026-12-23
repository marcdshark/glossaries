import Foundation

public struct Term: Hashable, Sendable {
    public let name: String
    public let explanation: String
}

extension Term {
    /// `- Term: What it means.` Also takes what agents easily write instead: `*` in front, a bold term, and the colon of Japanese and Chinese.
    fileprivate init?(line: Substring) {
        guard line.hasPrefix("- ") || line.hasPrefix("* ") else { return nil }
        let text = Self.withoutBoldTerm(line.dropFirst(2))
        guard let colon = Self.colon(in: text) else { return nil }
        let name = text[..<colon].trimmingCharacters(in: .whitespaces)
        let explanation = text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        if name.isEmpty || explanation.isEmpty { return nil }
        self.init(name: name, explanation: explanation)
    }

    /// The first one with a space after it, so not the one in 1:2. French has its own kinds of space. A wide colon needs none.
    private static func colon(in text: Substring) -> Substring.Index? {
        text.indices.first { place in
            text[place] == "：" || text[place] == ":" && text[text.index(after: place)...].first?.isWhitespace == true
        }
    }

    /// The colon can stand inside the marks or after them.
    private static func withoutBoldTerm(_ text: Substring) -> Substring {
        guard text.hasPrefix("**"), let end = text.dropFirst(2).firstRange(of: "**") else { return text }
        let bold = text[..<end.lowerBound].dropFirst(2)
        // Two marks that are part of the text have a whole term in between.
        if let colon = colon(in: bold), !bold[colon...].dropFirst().allSatisfy(\.isWhitespace) { return text }
        return bold + text[end.upperBound...]
    }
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
        let terms = lines.dropFirst().compactMap(Term.init(line:))
        guard !name.isEmpty, !terms.isEmpty else { return nil }
        self.id = id
        self.name = name
        self.terms = terms
    }
}
