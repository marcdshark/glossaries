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
    }

    /// Agents often make several, seconds or many minutes apart.
    @Test func everyLaterOneCountsOnce() throws {
        var it = try Waiting("food/bread.md")
        it.copy()
        #expect(!it.own.hasArrived)
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
        #expect(it.own.hasArrived)
        #expect(it.change() == [])
        it.reopen()
        try it.folder.write("food/wine.md", glossary("Wine", "Dry"))
        try it.folder.write("food/beer.md", glossary("Beer", "Hop"))
        #expect(it.change() == ["food/beer", "food/wine"])
        #expect(it.change() == [])
        // Your own edits after that are no news, and neither is one that was gone for a while.
        for path in ["food/bread.md", "food/tea.md", "food/wine.md"] {
            try it.folder.write(path, glossary("Better", "Word"), whole: true)
            #expect(it.change() == [])
        }
        let wine = it.folder.url.appending(path: "food/wine.md"), away = it.folder.base.appending(path: "wine.md")
        try FileManager.default.moveItem(at: wine, to: away)
        #expect(it.change() == [])
        try FileManager.default.moveItem(at: away, to: wine)
        #expect(it.change() == [])
        // With the next message it starts all over.
        it.copy()
        #expect(!it.own.hasArrived)
        #expect(it.change() == [])
    }

    /// The app tells which ones only got another name, or are ours. It tells so once.
    @Test func anotherNameIsNoNews() throws {
        var it = try Waiting("food/wine.md")
        it.copy()
        try FileManager.default.moveItem(at: it.folder.url.appending(path: "food/wine.md"), to: it.folder.url.appending(path: "food/red.md"))
        #expect(it.change(ours: ["food/red"]) == [])
        #expect(it.change() == [])
        #expect(!it.own.hasArrived)
    }

    /// What you were looking at stays, because a later one does not open by itself.
    @Test func aLaterOneLeavesTheOfferAlone() throws {
        var it = try Waiting()
        it.copy()
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
        it.own.offer()
        try it.folder.write("food/wine.md", glossary("Wine", "Dry"))
        #expect(it.change() == ["food/wine"])
        #expect(it.own.step == .offer)
    }

    /// The message did its work, so another folder later on is no reason to copy it again.
    @Test func anotherFolderAfterTheFirstOneEndsIt() throws {
        var it = try Waiting()
        it.copy()
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
        it.own.follow(it.folder.base.appending(path: "Other"))
        #expect(it.own.step == nil)
        try it.folder.write("food/wine.md", glossary("Wine", "Dry"))
        #expect(it.change() == [])
    }

    /// You threw them all away. That is no longer waiting for the first one.
    @Test func anEmptyFolderAfterTheFirstOneIsNotWaiting() throws {
        var it = try Waiting()
        it.copy()
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(it.change() == ["food/tea"])
        try FileManager.default.removeItem(at: it.folder.url.appending(path: "food"))
        #expect(it.change() == [])
        it.reopen()
        #expect(it.own.step == nil)
    }

    /// macOS reopened the app during the setup, and your agent still has the message.
    @Test func goesOnAfterARestart() throws {
        var it = try Waiting("food/bread.md")
        it.copy()
        let had = it.library.glossaries.map(\.id)
        // Made while the app was closed.
        try it.folder.write("food/tea.md", glossary("Tea", "Steep"))
        it.own = OwnMaker()
        it.own.goOn(in: it.folder.url, had: had, hasArrived: false)
        #expect(it.own.step == nil)
        #expect(it.change() == ["food/tea"])
        #expect(it.own.hasArrived)
        try it.folder.write("food/wine.md", glossary("Wine", "Dry"))
        #expect(it.change() == ["food/wine"])
        it.own = OwnMaker()
        it.own.goOn(in: it.folder.url, had: had, hasArrived: true)
        #expect(it.own.hasArrived)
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
