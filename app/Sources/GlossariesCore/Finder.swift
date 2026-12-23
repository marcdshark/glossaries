import Foundation

/// Finds glossaries by name and terms by term. Capitals, accents, hyphens and spaces do not matter.
public struct Finder: Sendable {
    public struct Match: Identifiable, Equatable, Sendable {
        public let glossary: Glossary
        /// The place of the term in the glossary, or nil for the glossary itself.
        public let term: Int?

        public var id: String { "\(glossary.id)#\(term ?? -1)" }
        public var name: String { term.map { glossary.terms[$0].name } ?? glossary.name }
    }

    /// How well a name fits, best first.
    private enum Fit: Int { case exact, start, wordStart, everyWord, middle, singular, slip }

    private let entries: [(match: Match, name: Spelling)]

    public init(_ glossaries: [Glossary]) {
        // Glossaries first: where two fit equally well, the earlier one wins.
        let matches = glossaries.map { Match(glossary: $0, term: nil) }
            + glossaries.flatMap { glossary in glossary.terms.indices.map { Match(glossary: glossary, term: $0) } }
        entries = matches.map { ($0, Spelling($0.name)) }
    }

    /// Best first. Within one kind of fit glossaries come first, then the shortest name, then the order of the files.
    public func find(_ query: String, most: Int) -> [Match] {
        let query = Spelling(query)
        guard !query.letters.isEmpty else { return [] }
        let singular = query.singular
        var found = entries.indices.compactMap { index in
            let name = entries[index].name
            return (fit(query, name) ?? singular.flatMap { [nil, .middle].contains(fit($0, name)) ? nil : .singular }).map { (index, $0) }
        }
        if found.isEmpty, query.letters.count >= 4 {
            found = entries.indices.filter { entries[$0].name.hasSlip(of: query.letters) }.map { ($0, .slip) }
        }
        func rank(_ index: Int, _ fit: Fit) -> (Int, Int, Int, Int) {
            (fit.rawValue, entries[index].match.term == nil ? 0 : 1, entries[index].name.letters.count, index)
        }
        return found.sorted { rank($0.0, $0.1) < rank($1.0, $1.1) }.prefix(most).map { entries[$0.0].match }
    }

    private func fit(_ query: Spelling, _ name: Spelling) -> Fit? {
        if name.has(query.letters, at: 0) { return name.letters.count == query.letters.count ? .exact : .start }
        if name.hasWord(query.letters) { return .wordStart }
        if query.words.count > 1, query.words.indices.allSatisfy({ name.hasWord(query.word($0)) }) { return .everyWord }
        return name.contains(query.letters) ? .middle : nil
    }
}

extension [Finder.Match] {
    /// Where this match is now, after the files changed.
    public func place(of match: Finder.Match?) -> Int? {
        firstIndex { $0.glossary.id == match?.glossary.id && $0.name == match?.name && ($0.term == nil) == (match?.term == nil) }
    }
}

/// A name with only its letters and digits, all small and without accents.
private struct Spelling {
    var letters: [UInt8] = []
    /// Where each word starts.
    var words: [Int] = []

    init(_ text: String) {
        let plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        // For letters such as ø and ß, which are not an accent on another letter.
        let latin = plain.applyingTransform(StringTransform("Latin-ASCII"), reverse: false) ?? plain
        for word in latin.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            words.append(letters.count)
            letters += Array(word.utf8)
        }
    }

    /// Without the s of a plural. Nil when it does not look like one, such as "loss" or "bus".
    var singular: Spelling? {
        guard letters.count > 3, letters.last == UInt8(ascii: "s"), letters.dropLast().last != UInt8(ascii: "s") else { return nil }
        var one = self
        one.letters.removeLast()
        return one
    }

    func word(_ index: Int) -> ArraySlice<UInt8> {
        letters[words[index]..<(index + 1 < words.count ? words[index + 1] : letters.count)]
    }

    func has(_ part: some Collection<UInt8>, at place: Int) -> Bool { letters[place...].starts(with: part) }

    func hasWord(_ part: some Collection<UInt8>) -> Bool { words.contains { has(part, at: $0) } }

    /// Within one word: across a space it would look like chance.
    func contains(_ part: [UInt8]) -> Bool {
        words.indices.contains { index in
            let word = word(index)
            return word.count >= part.count && word.dropLast(part.count - 1).indices.contains { word[$0] == part[0] && has(part, at: $0) }
        }
    }

    /// A word that starts with this part when one letter is wrong, missing, extra or swapped with the next.
    func hasSlip(of part: [UInt8]) -> Bool {
        words.contains { start in
            let name = letters[start...]
            let same = zip(name, part).prefix { $0 == $1 }.count
            let name1 = name.dropFirst(same), part1 = part.dropFirst(same)
            return name1.dropFirst().starts(with: part1.dropFirst())
                || name1.dropFirst().starts(with: part1)
                || name1.starts(with: part1.dropFirst())
                || name1.prefix(2).reversed().elementsEqual(part1.prefix(2)) && name1.dropFirst(2).starts(with: part1.dropFirst(2))
        }
    }
}
