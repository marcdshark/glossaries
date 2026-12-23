import Foundation
import Testing
@testable import GlossariesCore

@Suite struct Finding {
    private func finder(_ files: [(String, String, [String])]) -> Finder {
        Finder(files.map { id, name, terms in
            Glossary(id: id, text: "# \(name)\n" + terms.map { "- \($0): Something." }.joined(separator: "\n"))!
        })
    }
    private func names(_ query: String, in terms: String...) -> [String] {
        finder([("a/x", "Xx", terms)]).find(query, most: 100).map(\.name)
    }

    @Test func findsGlossariesByNameAndTermsByTerm() {
        let finder = finder([("design/motion", "Motion", ["Easing", "Motion path"]), ("film/editing", "Editing", ["Slow motion"])])
        let found = finder.find("motion", most: 100)
        #expect(found.map(\.name) == ["Motion", "Motion path", "Slow motion"])
        #expect(found.map(\.term) == [nil, 1, 0])
        #expect(found.map(\.glossary.name) == ["Motion", "Motion", "Editing"])
    }

    @Test func exactThenStartThenStartOfAWordThenMiddle() {
        #expect(names("cut", in: "Shortcut", "Jump cut", "Cutaway", "Cut") == ["Cut", "Cutaway", "Jump cut", "Shortcut"])
    }

    @Test func aGlossaryComesBeforeATermThatMatchesAsWell() {
        let finder = finder([("a/x", "Xx", ["Test"]), ("code/testing", "Testing methods", ["Other"])])
        #expect(finder.find("tes", most: 100).map(\.name) == ["Testing methods", "Test"])
        #expect(finder.find("test", most: 100).map(\.name) == ["Test", "Testing methods"])
    }

    @Test func shorterFirstThenTheOrderOfTheFile() {
        #expect(names("re", in: "Retrieval", "Recall", "Rerank") == ["Recall", "Rerank", "Retrieval"])
    }

    @Test(arguments: ["fan-out", "Fan out", "FANOUT", "fan‑out", " fan  out "]) func capitalsHyphensAndSpacesDoNotMatter(query: String) {
        #expect(names(query, in: "Fan-in", "Fan-out") == ["Fan-out"])
    }

    @Test func accentsDoNotMatter() {
        #expect(names("cliche", in: "Cliché") == ["Cliché"])
        #expect(names("Clichè", in: "Cliche") == ["Cliche"])
        #expect(names("smorrebrod", in: "Smørrebrød") == ["Smørrebrød"])
    }

    @Test func theMiddleStaysWithinOneWord() {
        #expect(names("omo", in: "Slow motion", "Promotion") == ["Promotion"])
    }

    @Test func otherAlphabetsWork() {
        #expect(names("用語", in: "用語集", "Term") == ["用語集"])
    }

    @Test func theStartOfEachWordInAnyOrder() {
        #expect(names("sec app", in: "Application security", "Security") == ["Application security"])
        #expect(names("fitts law", in: "Fitts's law") == ["Fitts's law"])
    }

    @Test(arguments: ["typgraphy", "typograohy", "tpyography", "typpography"]) func oneSlip(query: String) {
        #expect(names(query, in: "Typography", "Topology") == ["Typography"])
    }

    @Test func aSlipOnlyCountsWhenNothingElseFits() {
        #expect(names("test", in: "Text", "Contest") == ["Contest"])
        #expect(names("texr", in: "Text", "Contest") == ["Text"])
    }

    @Test func aPluralAlsoFindsTheSingular() {
        #expect(names("tokens", in: "Token", "Tokenizer", "Max tokens") == ["Max tokens", "Token", "Tokenizer"])
        #expect(names("design tokens", in: "Design token") == ["Design token"])
        #expect(names("APIs", in: "API design", "Capital") == ["API design"])
    }

    @Test func anSAtTheEndIsNotAlwaysAPlural() {
        #expect(names("loss", in: "Floss", "Los Angeles", "Loss") == ["Loss", "Floss"])
        #expect(names("bus", in: "Bus", "Button") == ["Bus"])
    }

    @Test func aShortWordIsNeverASlip() { #expect(names("cat", in: "Cut").isEmpty) }

    @Test(arguments: ["", "  ", "-"]) func nothingToFind(query: String) {
        #expect(names(query, in: "Fan-out").isEmpty)
    }

    @Test func nothingFound() { #expect(names("qwerty", in: "Fan-out").isEmpty) }

    @Test func notMoreThanAsked() {
        #expect(finder([("a/x", "Xx", ["Aa", "Ab", "Ac"])]).find("a", most: 2).map(\.name) == ["Aa", "Ab"])
    }
}

@Suite(.enabled(if: FileManager.default.fileExists(atPath: GlossaryFolder.real.path))) struct FindingInTheRealGlossaries {
    private static let glossaries = FolderContents(of: GlossaryFolder.real).glossaries
    private static let finder = Finder(glossaries)

    /// Typing a whole name always gives that name. One in five terms, because without optimizing this takes long.
    @Test func everyNameFindsItself() {
        for glossary in Self.glossaries {
            #expect(Self.finder.find(glossary.name, most: 1).first?.name == glossary.name)
            for (index, term) in glossary.terms.enumerated() where index % 5 == 0 {
                let found = Self.finder.find(term.name, most: 200)
                #expect(found.contains { $0.glossary.id == glossary.id && $0.name == term.name }, "\(glossary.id) \(term.name)")
            }
        }
    }

    @Test(arguments: [
        ("motion", "Motion"), ("evls", "Evals"), ("cicd", "CI/CD"), ("bisect", "Bisect"), ("typgraphy", "Typography"),
        ("data viz", "Data Visualization"), ("n+1", "N+1 query"), ("backpresure", "Backpressure"),
    ]) func firstOneFound(query: String, name: String) {
        #expect(Self.finder.find(query, most: 1).first?.name == name)
    }

    @Test(arguments: [("tokens", "Token"), ("embeddings", "Embedding"), ("hooks", "Hook"), ("subagents", "Subagent"), ("design tokens", "Design token")])
    func aPluralFindsTheTerm(query: String, name: String) {
        #expect(Self.finder.find(query, most: 6).contains { $0.name.lowercased().hasPrefix(name.lowercased()) })
    }

    /// Prints the time per letter over all of them. The limit is loose: it only catches something going badly wrong.
    @Test func fastOnEveryLetter() {
        let clock = ContinuousClock()
        let building = clock.measure { _ = Finder(Self.glossaries) }
        var times: [Duration] = []
        for glossary in Self.glossaries.prefix(15) {
            for word in [glossary.name, glossary.terms[0].name, "qzxwvk"] {
                for end in 1...word.count { times.append(clock.measure { _ = Self.finder.find(String(word.prefix(end)), most: 40) }) }
            }
        }
        times.sort()
        print("Search: \(times.count) letters, median \(times[times.count / 2]), slowest \(times.last!); getting ready \(building)")
        #expect(times[times.count / 2] < .milliseconds(50))
    }
}
