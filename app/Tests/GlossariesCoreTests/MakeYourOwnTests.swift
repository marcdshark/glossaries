import Foundation
import Testing
@testable import GlossariesCore

@Suite struct MessageForYourAgent {
    private func lines(for path: String) -> [String] { AgentMessage.text(for: URL(filePath: path)).components(separatedBy: "\n") }

    @Test(arguments: ["/Users/sam/Glossaries", "/Users/sam/My Glossaries 2", "/Users/sam/Glossen für später/術語"])
    func thePathStandsOnALineOfItsOwn(path: String) {
        #expect(lines(for: path).contains(path))
    }

    /// An agent once saved a glossary next to the folder instead of in it.
    @Test func theExampleSaysWhereAFileGoesInFull() {
        #expect(AgentMessage.text(for: URL(filePath: "/Users/sam/My Words")).contains(" /Users/sam/My Words/food/coffee-brewing.md"))
        #expect(AgentMessage.text(for: URL(filePath: "/Users/sam/One\nTwo")).contains(#" $'/Users/sam/One\nTwo/food/coffee-brewing.md'"#))
    }

    @Test(arguments: [
        "/Users/sam/Sam's \"best\" words", "/Users/sam/$HOME `date` & more; \\ #1 *", "/Users/sam/Ends with a space ", "/Users/sam/Two  spaces",
        "/Users/sam/Sam’s words",
    ])
    func aTrickyPathIsAlsoThereReadyForACommand(path: String) throws {
        let lines = lines(for: path)
        #expect(lines.contains(path))
        #expect(lines.contains { $0.hasSuffix(AgentMessage.quoted(path)) })
    }

    @Test func aPathThatBreaksTheLineIsOnlyThereQuoted() {
        let path = "/Users/sam/One\nTwo"
        let text = AgentMessage.text(for: URL(filePath: path))
        #expect(!text.contains(path))
        #expect(text.contains(#"$'/Users/sam/One\nTwo'"#))
    }

    /// What a real shell makes of it.
    @Test(arguments: [
        "/a/b", "/a/My Words", "/a/Sam's \"best\"", "/a/$HOME `date` $(date)", "/a/back\\slash\\n", "/a/new\nline's", "/a/tab\tbell\u{7}\\", "/a/術語 é",
        "/a/ends with a space ",
    ])
    func aShellReadsTheQuotedPathAsItIs(path: String) throws {
        let shell = Process(), output = Pipe()
        shell.executableURL = URL(filePath: "/bin/zsh")
        shell.arguments = ["-fc", "printf %s \(AgentMessage.quoted(path))"]
        shell.standardOutput = output
        try shell.run()
        let read = try #require(try output.fileHandleForReading.readToEnd())
        #expect(String(decoding: read, as: UTF8.self) == path)
    }

    /// Otherwise every agent would copy the mistake.
    @Test func theExampleInItIsAGlossary() throws {
        let lines = lines(for: "/Users/sam/Glossaries")
        let start = try #require(lines.firstIndex { $0.hasPrefix("# ") })
        let example = lines[start...].prefix { !$0.isEmpty }
        let glossary = try #require(Glossary(id: "a/b", text: example.joined(separator: "\n")))
        #expect(glossary.terms.count == example.count - 1)
        #expect(glossary.terms.count >= 3)
        #expect(glossary.terms.allSatisfy { $0.explanation.count < 90 && $0.explanation.hasSuffix(".") })
    }
}

@Suite struct AFreeName {
    let test: TestFolder
    var place: URL { test.base.appending(path: "Glossaries") }

    init() throws { test = try TestFolder(make: false) }

    private var names: [String] { get throws { try FileManager.default.contentsOfDirectory(atPath: test.base.path).sorted() } }

    @Test func theNameItselfWhenNothingIsThere() throws {
        #expect(try FreeName.makeFolder(at: place).lastPathComponent == "Glossaries")
        #expect(try names == ["Glossaries"])
    }

    @Test func theNextOneWhenThereIsAFolder() throws {
        for name in ["Glossaries", "Glossaries 2"] {
            try FileManager.default.createDirectory(at: test.base.appending(path: name), withIntermediateDirectories: false)
        }
        #expect(try FreeName.makeFolder(at: place).lastPathComponent == "Glossaries 3")
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.path).isEmpty)
    }

    /// The disk decides, and on a normal Mac these two are the same.
    @Test func aNameThatDiffersOnlyInUpperAndLowerCaseIsTaken() throws {
        try FileManager.default.createDirectory(at: test.base.appending(path: "glossaries"), withIntermediateDirectories: false)
        let isSame = FileManager.default.fileExists(atPath: place.path)
        #expect(try FreeName.makeFolder(at: place).lastPathComponent == (isSame ? "Glossaries 2" : "Glossaries"))
    }

    @Test func aFileOrALinkThatLeadsNowhereCountsToo() throws {
        try Data("mine".utf8).write(to: place)
        try FileManager.default.createSymbolicLink(at: test.base.appending(path: "Glossaries 2"), withDestinationURL: test.base.appending(path: "gone"))
        #expect(try FreeName.makeFolder(at: place).lastPathComponent == "Glossaries 3")
        #expect(try String(contentsOf: place, encoding: .utf8) == "mine")
        #expect(!FileManager.default.fileExists(atPath: test.base.appending(path: "gone").path))
    }

    @Test func saysSoWhenItCannotMakeOne() throws {
        #expect(throws: (any Error).self) { try FreeName.makeFolder(at: test.base.appending(path: "not there/Glossaries")) }
        #expect(throws: (any Error).self) { try FreeName.first(for: place) { _ in false } }
        #expect(try names.isEmpty)
    }
}
