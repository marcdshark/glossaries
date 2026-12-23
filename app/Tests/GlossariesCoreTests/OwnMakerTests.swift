import Foundation
import Testing
@testable import GlossariesCore

/// What the panel says after you copied the message for your agent, with a real folder.
private struct Waiting {
    let folder: TestFolder
    var own = OwnMaker()

    init(_ paths: String...) throws {
        folder = try TestFolder()
        for path in paths { try folder.write(path, glossary(path, "Word")) }
    }

    /// The folder as the app sees it once everything is quiet.
    var library: Library {
        var library = Library(settle: 0, patience: 0)
        _ = library.take(folder.contents, at: 0)
        return library
    }
    mutating func copy() { own.copied(for: folder.url, library) }
    mutating func change(ours: Set<String> = []) -> [String] { own.changed(to: library, except: ours).map(\.id) }
    mutating func reopen() {
        own.closed()
        own.opened(library, isFree: true)
    }
}

@Suite struct WaitingForYourAgent {
    @Test func theFirstOneArrives() throws {
        var it = try Waiting()
        it.copy()
        #expect(it.own.step == .copied(1))
        it.copy()
        #expect(it.own.step == .copied(2))
        it.reopen()
        #expect(it.own.step == .waiting)
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
        #expect(it.own.step == nil)
        // Only the first time.
        try it.folder.write("food/wine.md", glossary("Wine", "Dry"))
        #expect(it.change() == [])
    }

    /// You answer your agent by dictating, so the message makes way.
    @Test func itStillExpectsOneAfterTheMessageIsGone() throws {
        var it = try Waiting("food/wine.md")
        it.copy()
        it.own.end()
        #expect(it.own.step == nil)
        it.reopen()
        #expect(it.own.step == nil)
        #expect(it.change() == [])
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
    }

    @Test func aBetterVersionCountsAndOursDoNot() throws {
        var it = try Waiting("food/wine.md")
        it.copy()
        try it.folder.write("code/swift.md", glossary("Swift", "Actor"))
        #expect(it.change(ours: ["code/swift"]) == [])
        try it.folder.write("food/wine.md", glossary("Wine", "Dry"), whole: true)
        #expect(it.change(ours: ["code/swift"]) == ["food/wine"])
    }

    /// Its disk is not connected for a while. What comes back with it is not new.
    @Test func aFolderThatIsGoneAndBack() throws {
        var it = try Waiting("food/wine.md")
        it.copy()
        try FileManager.default.moveItem(at: it.folder.url, to: it.folder.base.appending(path: "away"))
        #expect(it.change() == [])
        #expect(it.own.step == nil)
        it.reopen()
        #expect(it.own.step == nil)
        try FileManager.default.moveItem(at: it.folder.base.appending(path: "away"), to: it.folder.url)
        #expect(it.change() == [])
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
    }

    @Test(arguments: ["tea.md", "food/drinks/tea.md", "food/tea.md"])
    func filesThatAreNoGlossary(path: String) throws {
        var it = try Waiting()
        it.copy()
        try it.folder.write(path, path == "food/tea.md" ? "Sorry, no list." : glossary("Tea", "Steep"))
        #expect(it.change() == [])
        #expect(it.own.step == .strays)
        it.reopen()
        #expect(it.own.step == .strays)
        try it.folder.write("drinks/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["drinks/tea"])
        #expect(it.own.step == nil)
    }

    /// Your own notes that were there already are not what your agent did.
    @Test func filesThatWereThereBefore() throws {
        var it = try Waiting("notes.md")
        it.copy()
        #expect(it.change() == [])
        #expect(it.own.step == .copied(1))
        it.reopen()
        #expect(it.own.step == .waiting)
    }

    @Test func anotherFolderNeedsAnotherMessage() throws {
        var it = try Waiting()
        it.own.follow(it.folder.url)
        #expect(it.own.step == nil)
        it.copy()
        it.own.follow(it.folder.url)
        #expect(it.own.step == nil)
        it.own.follow(it.folder.base.appending(path: "Other"))
        #expect(it.own.step == .moved)
        // It was closed when you chose the folder.
        it.own.opened(it.library, isFree: true)
        #expect(it.own.step == .moved)
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == [])
        it.own.end()
        it.reopen()
        #expect(it.own.step == nil)
    }

    @Test func theOfferGoesWhenYouCloseThePanel() throws {
        var it = try Waiting("food/wine.md")
        it.own.offer()
        #expect(it.own.step == .offer)
        #expect(it.change() == [])
        #expect(it.own.step == .offer)
        it.reopen()
        #expect(it.own.step == nil)
    }

    @Test func withoutThePermissionThatComesFirst() throws {
        var it = try Waiting()
        it.copy()
        it.own.closed()
        it.own.opened(it.library, isFree: false)
        #expect(it.own.step == nil)
    }
}

@Suite struct FilesThatAreNoGlossary {
    /// Your agent may still be writing it.
    @Test func countAfterAWhile() throws {
        let folder = try TestFolder()
        var library = Library(settle: 1, patience: 10)
        _ = library.take(folder.contents, at: 0)
        #expect(!library.hasStrays)
        try folder.write("tea.md", glossary("Tea", "Steep"))
        _ = library.take(folder.contents, at: 5)
        #expect(!library.hasStrays)
        #expect(library.nextLook == 15)
        _ = library.take(folder.contents, at: 15)
        #expect(library.hasStrays)
        #expect(library.nextLook == nil)
        try folder.write("food/tea.md", glossary("Tea", "Steep"))
        _ = library.take(folder.contents, at: 16)
        #expect(!library.hasStrays)
    }

    @Test(arguments: ["readme.md", "food/README.md", "notes.txt", ".git/one.md"]) func notJustAnything(path: String) throws {
        let folder = try TestFolder()
        try folder.write(path, "x")
        #expect(!folder.contents.hasStrays)
    }
}
