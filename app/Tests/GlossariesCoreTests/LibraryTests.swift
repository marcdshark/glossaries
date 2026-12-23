import Foundation
import Testing
@testable import GlossariesCore

/// A folder that is looked at now and then. A version counts after 1 second, and an unfinished file goes after 10.
private struct Watched {
    let folder: TestFolder
    var library: Library
    var now = 0.0

    init(_ files: [String: String] = [:]) throws {
        folder = try TestFolder()
        for (path, text) in files { try folder.write(path, text) }
        library = Library(settle: 1, patience: 10)
        look()
    }

    var ids: [String] { library.glossaries.map(\.id) }
    func terms(_ id: String) -> [String]? { library.glossaries.first { $0.id == id }?.terms.map(\.name) }

    /// Looks at the folder, `after` seconds later.
    @discardableResult mutating func look(after: Double = 0) -> [String: String] {
        now += after
        return library.take(folder.contents, at: now)
    }
}

@Suite struct WhenFilesChange {
    @Test func beforeTheFirstLookItSaysSo() {
        let library = Library(settle: 1, patience: 10)
        #expect(library.folder == .unread)
        #expect(library.glossaries.isEmpty)
    }

    @Test func whatIsThereAtTheStartShowsAtOnce() throws {
        let watched = try Watched(["music/theory.md": glossary("Theory", "Chord"), "code/swift.md": glossary("Swift", "Actor")])
        #expect(watched.ids == ["code/swift", "music/theory"])
        #expect(watched.library.folder == .found)
        #expect(watched.library.nextLook == nil)
    }

    @Test func aNewOneShowsOnceItStaysTheSame() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.write("a/two.md", glossary("Two", "y"))
        watched.look()
        #expect(watched.ids == ["a/one"])
        #expect(watched.library.nextLook == 1)
        watched.look(after: 1)
        #expect(watched.ids == ["a/one", "a/two"])
        #expect(watched.library.nextLook == nil)
    }

    @Test func theVeryFirstOneNeverShowsHalfEither() throws {
        var watched = try Watched()
        try watched.folder.write("a/one.md", "# One\n- x: What x")
        watched.look()
        #expect(watched.ids.isEmpty)
        try watched.folder.write("a/one.md", glossary("One", "x", "y"))
        watched.look(after: 0.9)
        #expect(watched.ids.isEmpty)
        watched.look(after: 1)
        #expect(watched.terms("a/one") == ["x", "y"])
    }

    @Test(arguments: [false, true]) func aChangedOneShowsOnceItStaysTheSame(whole: Bool) throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.write("a/one.md", glossary("One", "x", "y"), whole: whole)
        watched.look()
        #expect(watched.terms("a/one") == ["x"])
        watched.look(after: 1)
        #expect(watched.terms("a/one") == ["x", "y"])
    }

    @Test func aFileWrittenInPiecesNeverShowsHalf() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x", "y", "z")])
        for piece in ["", "# One\n", "- x: New.\n", "- y: Ne", "w.\n", "- z: New.\n"] {
            if piece.isEmpty { try watched.folder.write("a/one.md", "") } else { try watched.folder.add("a/one.md", to: piece) }
            watched.look(after: 0.6)
            #expect(watched.library.glossaries.first?.terms.first?.explanation == "What x means.")
        }
        watched.look(after: 1)
        #expect(watched.library.glossaries.first?.terms.map(\.explanation) == ["New.", "New.", "New."])
    }

    /// An agent can empty the file first and think for a while before it writes.
    @Test(arguments: ["", "# One\n", "Sorry, I could not do that."]) func anUnfinishedFileKeepsTheGoodVersionForLonger(text: String) throws {
        var watched = try Watched(["a/one.md": glossary("One", "x"), "a/two.md": glossary("Two", "y")])
        try watched.folder.write("a/one.md", text)
        watched.look()
        watched.look(after: 9)
        #expect(watched.ids == ["a/one", "a/two"])
        watched.look(after: 1)
        #expect(watched.ids == ["a/two"])
        try watched.folder.write("a/one.md", glossary("One", "z"))
        watched.look()
        watched.look(after: 1)
        #expect(watched.terms("a/one") == ["z"])
    }

    @Test func aDeletedOneGoes() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x"), "a/two.md": glossary("Two", "y")])
        try watched.folder.delete("a/one.md")
        watched.look()
        #expect(watched.ids == ["a/one", "a/two"])
        #expect(watched.look(after: 1).isEmpty)
        #expect(watched.ids == ["a/two"])
    }

    @Test func oneThatIsDeletedAndWrittenAgainNeverLeaves() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.delete("a/one.md")
        watched.look()
        try watched.folder.write("a/one.md", glossary("One", "x", "y"))
        watched.look(after: 0.9)
        #expect(watched.terms("a/one") == ["x"])
        watched.look(after: 1)
        #expect(watched.terms("a/one") == ["x", "y"])
    }

    @Test func aChangeThatIsUndoneInTimeIsNoChange() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.write("a/one.md", glossary("One", "y"))
        watched.look()
        try watched.folder.write("a/one.md", glossary("One", "x"))
        watched.look(after: 0.5)
        #expect(watched.library.nextLook == nil)
    }

    @Test func aBusyFileDoesNotHoldUpTheOthers() throws {
        var watched = try Watched(["a/busy.md": glossary("Busy", "x")])
        try watched.folder.write("a/new.md", glossary("New", "y"))
        for round in 0...2 {
            try watched.folder.write("a/busy.md", glossary("Busy", "x\(round)"))
            watched.look(after: 0.5)
        }
        #expect(watched.ids == ["a/busy", "a/new"])
        #expect(watched.terms("a/busy") == ["x"])
    }

    @Test func badFilesNeverHideTheGoodOnes() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.write("a/empty.md", "")
        try watched.folder.write("a/prose.md", "Just some notes")
        try Data([0xFF, 0xFE, 0x00, 0xD8]).write(to: watched.folder.url.appending(path: "a/bytes.md"))
        try FileManager.default.createDirectory(at: watched.folder.url.appending(path: "a/folder.md"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: watched.folder.url.appending(path: "a/loop.md"), withDestinationURL: watched.folder.url.appending(path: "a/loop.md"))
        watched.look()
        #expect(watched.library.nextLook == nil)
        #expect(watched.ids == ["a/one"])
    }
}

@Suite struct WhatCannotBeRead {
    private func lock(_ url: URL, _ isLocked: Bool = true) throws {
        try FileManager.default.setAttributes([.posixPermissions: isLocked ? 0 : 0o755], ofItemAtPath: url.path)
    }

    @Test(arguments: ["a", "a/one.md"]) func keepsItsGoodVersion(path: String) throws {
        var watched = try Watched(["a/one.md": glossary("One", "x"), "b/two.md": glossary("Two", "y")])
        let item = watched.folder.url.appending(path: path)
        try lock(item)
        watched.look()
        watched.look(after: 100)
        #expect(watched.ids == ["a/one", "b/two"])
        #expect(watched.library.nextLook == nil)
        try lock(item, false)
        try watched.folder.delete("a/one.md")
        watched.look()
        watched.look(after: 1)
        #expect(watched.ids == ["b/two"])
    }

    @Test func alsoWhenItStartedToChange() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.write("a/one.md", glossary("One", "y"))
        watched.look()
        try lock(watched.folder.url.appending(path: "a/one.md"))
        watched.look(after: 0.5)
        #expect(watched.library.nextLook == nil)
        #expect(watched.terms("a/one") == ["x"])
    }

    @Test func aFolderYouMayNotOpenIsNotMissing() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try lock(watched.folder.url)
        defer { try? lock(watched.folder.url, false) }
        watched.look()
        watched.look(after: 100)
        #expect(watched.library.folder == .refused)
        #expect(watched.ids == ["a/one"])
        #expect(watched.folder.contents.folder == .refused)
    }

    /// Reading a pipe waits forever, and a file this big is no glossary.
    @Test(.timeLimit(.minutes(1))) func pipesAndHugeFilesAreLeftAlone() throws {
        let folder = try TestFolder()
        try folder.write("a/one.md", glossary("One", "x"))
        try folder.write("a/huge.md", glossary("Huge", String(repeating: "x", count: 1_000_000)))
        #expect(mkfifo(folder.url.appending(path: "a/pipe.md").path, 0o644) == 0)
        #expect(folder.contents.glossaries.map(\.id) == ["a/one"])
    }
}

@Suite struct WhenAFileIsRenamed {
    @Test(arguments: ["a/new.md", "b/one.md", "a/ONE.md"]) func itIsKnownByItsTerms(new: String) throws {
        var watched = try Watched(["a/one.md": glossary("One", "x"), "b/two.md": glossary("Two", "y")])
        try watched.folder.move("a/one.md", to: new)
        watched.look()
        #expect(watched.ids == ["a/one", "b/two"])
        #expect(watched.look(after: 1) == ["a/one": String(new.dropLast(3))])
        #expect(watched.ids.sorted() == ["b/two", String(new.dropLast(3))].sorted())
    }

    @Test func alsoWhenItGetsANewNameInside() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.delete("a/one.md")
        try watched.folder.write("a/new.md", glossary("New", "x"))
        watched.look()
        #expect(watched.look(after: 1) == ["a/one": "a/new"])
    }

    @Test func alsoAWholeArea() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x"), "a/two.md": glossary("Two", "y")])
        try watched.folder.move("a", to: "b")
        watched.look()
        #expect(watched.look(after: 1) == ["a/one": "b/one", "a/two": "b/two"])
    }

    @Test func alsoWhenTheNewFileComesALittleLater() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.delete("a/one.md")
        watched.look()
        try watched.folder.write("a/new.md", glossary("One", "x"))
        watched.look(after: 0.8)
        #expect(watched.look(after: 0.2).isEmpty)
        #expect(watched.ids == ["a/one"])
        #expect(watched.look(after: 0.8) == ["a/one": "a/new"])
        #expect(watched.ids == ["a/new"])
        #expect(watched.library.nextLook == nil)
    }

    @Test func otherTermsMeanAnotherGlossary() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.delete("a/one.md")
        try watched.folder.write("a/new.md", glossary("One", "y"))
        watched.look()
        #expect(watched.look(after: 1).isEmpty)
        #expect(watched.ids == ["a/new"])
    }

    @Test func twoThatFitAreAGuess() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x")])
        try watched.folder.delete("a/one.md")
        try watched.folder.write("a/new.md", glossary("One", "x"))
        try watched.folder.write("a/newer.md", glossary("One", "x"))
        watched.look()
        #expect(watched.look(after: 1).isEmpty)
    }
}

@Suite struct WhenTheFolderIsGone {
    @Test func missingIsNotEmpty() throws {
        #expect(try Watched().library.folder == .found)
        #expect(try TestFolder(make: false).contents.folder == .missing)
        // A file is not a folder.
        let folder = try TestFolder(make: false)
        try Data().write(to: folder.url)
        #expect(folder.contents.folder == .missing)
    }

    @Test func itsGlossariesStayForAMomentAndComeBack() throws {
        var watched = try Watched(["a/one.md": glossary("One", "x"), "a/two.md": glossary("Two", "y")])
        let away = watched.folder.base.appending(path: "Away")
        try FileManager.default.moveItem(at: watched.folder.url, to: away)
        watched.look()
        #expect(watched.ids == ["a/one", "a/two"])
        watched.look(after: 1)
        #expect(watched.ids.isEmpty)
        #expect(watched.library.folder == .missing)
        try FileManager.default.moveItem(at: away, to: watched.folder.url)
        watched.look(after: 5)
        // Not yet found and empty, because that would say so for a second.
        #expect(watched.library.folder == .missing)
        watched.look(after: 1)
        #expect(watched.ids == ["a/one", "a/two"])
        #expect(watched.library.folder == .found)
    }
}

@Suite struct WhereYouAreAfterAChange {
    private func glossaries(_ ids: String...) -> [Glossary] { ids.map { Glossary(id: $0, text: glossary($0, "x"))! } }

    @Test func theOpenGlossaryStaysOpen() {
        #expect(Page.glossary("a").after(renamed: [:], in: glossaries("a", "b")) == .glossary("a"))
        #expect(Page.list.after(renamed: ["a": "b"], in: glossaries("b")) == .list)
    }

    @Test func aRenamedOneToo() {
        #expect(Page.glossary("a").after(renamed: ["a": "c"], in: glossaries("b", "c")) == .glossary("c"))
    }

    @Test func aDeletedOneLeadsToTheFullList() {
        #expect(Page.glossary("a").after(renamed: [:], in: glossaries("b")) == .list)
    }

    /// For example a disk that is unplugged for a moment.
    @Test func withoutAnyGlossariesItWaitsForItsOwn() {
        #expect(Page.glossary("a").after(renamed: [:], in: []) == .glossary("a"))
    }

    @Test func afterEverythingWasGoneYouGoBackToWhatYouWereReading() {
        #expect(Page.list.after(renamed: [:], in: glossaries("a", "b"), backTo: "b") == .glossary("b"))
        // It may come back later than the others.
        #expect(Page.list.after(renamed: [:], in: glossaries("a"), backTo: "b") == .list)
        #expect(Page.glossary("b").after(renamed: [:], in: glossaries("a"), backTo: "b") == .list)
        #expect(Page.list.after(renamed: [:], in: [], backTo: "b") == .list)
    }

    @Test func aRenamedOneKeepsItsPlaceInTheRow() {
        var recents = Recents(row: ["c", "b", "a"], used: ["b", "a", "c"])
        recents.follow(["b": "x"])
        #expect(recents == Recents(row: ["c", "x", "a"], used: ["x", "a", "c"]))
    }

    @Test func namesThatSwapStayApart() {
        var recents = Recents(row: ["b", "a"], used: ["a", "b"])
        recents.follow(["a": "b", "b": "a"])
        #expect(recents == Recents(row: ["a", "b"], used: ["b", "a"]))
    }

    @Test func oneThatIsAlreadyInTheRowIsNotThereTwice() {
        var recents = Recents(row: ["c", "b", "a"], used: ["b", "a", "c"])
        recents.follow(["b": "a"])
        #expect(recents == Recents(row: ["c", "a"], used: ["a", "c"]))
    }

    @Test func theResultYouHadSelectedStaysSelected() {
        let old = [Glossary(id: "a/one", text: glossary("One", "token", "tokens"))!]
        let new = [Glossary(id: "a/one", text: glossary("One", "extra", "token", "tokens"))!, Glossary(id: "a/zero", text: glossary("Token", "x"))!]
        let before = Finder(old).find("token", most: 9), after = Finder(new).find("token", most: 9)
        #expect(after.map(\.name) == ["Token", "token", "tokens"])
        #expect(after.place(of: before[1]) == 2)
        #expect(after.place(of: Finder(old).find("one", most: 9).first) == nil)
        #expect(after.place(of: nil) == nil)
    }
}
