import Foundation
import Testing
@testable import GlossariesCore

@Suite struct GlossaryParsing {
    @Test func nameAndTermsInFileOrder() {
        let glossary = Glossary(id: "business/finance", text: """
            # Personal finance
            - LTV:CAC ratio: Lifetime value divided by cost; 3:1 is common.
            - Chord role: One of three: rest, away or tension.
            """)
        #expect(glossary?.name == "Personal finance")
        #expect(glossary?.area == "business")
        #expect(glossary?.terms == [
            Term(name: "LTV:CAC ratio", explanation: "Lifetime value divided by cost; 3:1 is common."),
            Term(name: "Chord role", explanation: "One of three: rest, away or tension."),
        ])
    }

    @Test func linesThatDoNotFitAreSkipped() {
        let glossary = Glossary(id: "a/b", text: "# B\r\n\r\nSome prose: here\r\n- no colon\r\n- : nothing\r\n- Empty: \r\n- Good: Yes.\r\n- Half")
        #expect(glossary?.terms == [Term(name: "Good", explanation: "Yes.")])
    }

    /// What agents write by themselves, above all in other languages.
    @Test(arguments: [
        ("- 抽出：成分が溶け出すこと。", "抽出", "成分が溶け出すこと。"),
        ("- 抽出 ：　成分が溶け出すこと。", "抽出", "成分が溶け出すこと。"),
        ("- Extraction\u{A0}:\u{A0}Ce qui se dissout.", "Extraction", "Ce qui se dissout."),
        ("- Extraction\u{202F}:\u{202F}Ce qui se dissout.", "Extraction", "Ce qui se dissout."),
        ("* Bloom: The first water.", "Bloom", "The first water."),
        ("- **Bloom**: The first water.", "Bloom", "The first water."),
        ("- **Bloom:** The first water.", "Bloom", "The first water."),
        ("* **蒸らし：**最初に注ぐこと。", "蒸らし", "最初に注ぐこと。"),
        ("- **Ratio 1:2:** Coffee to water.", "Ratio 1:2", "Coffee to water."),
    ])
    func otherWaysToWriteATerm(line: String, name: String, explanation: String) {
        #expect(Glossary(id: "a/b", text: "# B\n" + line)?.terms == [Term(name: name, explanation: explanation)])
    }

    @Test(arguments: [
        ("- Rule: 80/20: Most comes from little.", "Rule", "80/20: Most comes from little."),
        ("- Ratio 1:2: Coffee to water.", "Ratio 1:2", "Coffee to water."),
        ("- Bloom: Say it like this：slowly.", "Bloom", "Say it like this：slowly."),
        ("- Bloom: The **first** water.", "Bloom", "The **first** water."),
        ("- **kwargs: Named values, passed on with **: too.", "**kwargs", "Named values, passed on with **: too."),
        ("- __init__: Sets up a new object.", "__init__", "Sets up a new object."),
        ("- a * b: One times the other.", "a * b", "One times the other."),
    ])
    func whatIsPartOfTheTextStays(line: String, name: String, explanation: String) {
        #expect(Glossary(id: "a/b", text: "# B\n" + line)?.terms == [Term(name: name, explanation: explanation)])
    }

    @Test(arguments: ["1. Bloom: Water.", "- Bloom:Water.", "- Bloom – Water.", "*Bloom: Water.", "Bloom: Water.", "- ****: Water.", "- **Bloom**"])
    func otherLinesAreStillNoTerms(line: String) {
        #expect(Glossary(id: "a/b", text: "# B\n" + line) == nil)
    }

    @Test(arguments: ["", "- Term: No heading.", "# Only a heading\n", "#\n- Term: Empty name."])
    func filesThatDoNotFitAreNotGlossaries(text: String) {
        #expect(Glossary(id: "a/b", text: text) == nil)
    }
}

@Suite struct GlossaryFolder {
    @Test func readsOnlyGlossariesOneFolderDeep() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        func write(_ path: String, _ data: Data) throws {
            let file = folder.appending(path: path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file)
        }
        let good = Data("# Good\n- Term: Yes.\n".utf8)
        for path in ["music/theory.md", "code/swift.md", "code/README.md", "README.md", "loose.md", ".git/x.md", "code/notes.txt", "code/deep/er.md"] {
            try write(path, good)
        }
        try write("code/broken.md", Data([0xFF, 0xFE, 0x00, 0xD8]))
        #expect(FolderContents(of: folder).glossaries.map(\.id) == ["code/swift", "music/theory"])
    }

    @Test func linkedFoldersAreRead() throws {
        let files = FileManager.default
        let base = files.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? files.removeItem(at: base) }
        let real = base.appending(path: "real"), link = base.appending(path: "link")
        try files.createDirectory(at: real.appending(path: "music"), withIntermediateDirectories: true)
        try Data("# Good\n- Term: Yes.\n".utf8).write(to: real.appending(path: "music/theory.md"))
        try files.createSymbolicLink(at: link, withDestinationURL: real)
        try files.createSymbolicLink(at: real.appending(path: "sound"), withDestinationURL: real.appending(path: "music"))
        #expect(FolderContents(of: link).glossaries.map(\.id) == ["music/theory", "sound/theory"])
    }

    @Test func missingFolderIsEmpty() {
        #expect(FolderContents(of: URL(filePath: "/nowhere/at/all")).glossaries.isEmpty)
    }

    /// The glossaries in this repo.
    static let real = ProcessInfo.processInfo.environment["GLOSSARIES"].map { URL(filePath: $0) }
        ?? URL(filePath: #filePath).appending(path: "../../../../glossaries").standardizedFileURL

    /// Rebuilds every file from what was read and compares it with the file itself, so a lost term or word fails.
    @Test(.enabled(if: FileManager.default.fileExists(atPath: real.path)))
    func realGlossariesLoseNothing() throws {
        var files: [String: String] = [:]
        for area in try FileManager.default.contentsOfDirectory(atPath: Self.real.path) where !area.hasPrefix(".") {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: Self.real.path + "/" + area)) ?? []
            for name in names where name.hasSuffix(".md") && name != "README.md" {
                files["\(area)/\(name.dropLast(3))"] = try String(contentsOfFile: "\(Self.real.path)/\(area)/\(name)", encoding: .utf8)
            }
        }
        let glossaries = FolderContents(of: Self.real).glossaries
        #expect(glossaries.count == files.count)
        #expect(files.count >= 91)
        for glossary in glossaries {
            let lines = ["# " + glossary.name] + glossary.terms.map { "- \($0.name): \($0.explanation)" }
            #expect(lines.joined(separator: "\n") == files[glossary.id]?.trimmingCharacters(in: .newlines))
        }
        print("Read \(glossaries.count) glossaries, \(glossaries.map(\.terms.count).reduce(0, +)) terms")
    }
}
