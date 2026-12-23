import Foundation
import Testing
@testable import GlossariesCore

/// A home folder with nothing in it, and a repo to install from.
private struct Home {
    let folder: TestFolder
    let fake: FakeRepo
    let ours: OurGlossaries
    static let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    init(
        _ glossaries: [String: String] = ["code/swift": glossary("Swift", "Actor"), "music/theory": glossary("Theory", "Chord")],
        trade: @escaping OurGlossaries.Trade = OurGlossaries.trade
    ) throws {
        folder = try TestFolder()
        fake = FakeRepo(glossaries)
        ours = OurGlossaries(repo: fake.repo, records: folder.base.appending(path: "Records"), trade: trade)
    }

    var place: URL { folder.url.appending(path: "Glossaries") }
    func install() async throws { _ = try await ours.install(at: place, now: Self.start) }
    func news(after seconds: Double = 0) async -> News? {
        await ours.news(in: place, checkAfter: 100, now: Self.start + seconds)
    }

    /// Everything in the home folder, hidden files too, with what is in it.
    var files: [String: String] {
        let base = folder.url.path + "/"
        return (try? FileManager.default.subpathsOfDirectory(atPath: base))?.reduce(into: [:]) { files, path in
            files[path] = try? String(contentsOfFile: base + path, encoding: .utf8)
        } ?? [:]
    }
    func text(_ id: String) -> String? { files["Glossaries/\(id).md"] }
    func write(_ id: String, _ text: String) throws { try folder.write("Glossaries/\(id).md", text) }
    func delete(_ id: String) throws { try folder.delete("Glossaries/\(id).md") }

    func at(_ name: String) -> URL { folder.url.appending(path: name) }
    /// Copies like the command line and Finder do, with everything macOS keeps about it.
    func copy(_ one: String, to other: String) throws { try FileManager.default.copyItem(at: at(one), to: at(other)) }
    func change(_ id: String, mode: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: place.appending(path: id).path)
    }

    var records: [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder.base.appending(path: "Records"), includingPropertiesForKeys: nil)) ?? []
    }
}

@Suite struct InstallingOurs {
    @Test func putsThemInAFolderOfYourOwn() async throws {
        let home = try Home()
        let made = try await home.ours.install(at: home.place)
        #expect(made.folder.path == home.place.path)
        #expect(made.count == 2)
        #expect(home.files == ["Glossaries/code/swift.md": glossary("Swift", "Actor"), "Glossaries/music/theory.md": glossary("Theory", "Chord")])
        #expect(FolderContents(of: made.folder).glossaries.map(\.id) == ["code/swift", "music/theory"])
        #expect(home.fake.requests == [OurRepo.archive])
        #expect(await home.news() == News(new: 0, updated: 0))
    }

    @Test func neverUsesAFolderThatIsThere() async throws {
        let home = try Home()
        // Empty, with something in it, a file, and a link to nowhere. This disk ignores upper and lower case.
        try FileManager.default.createDirectory(at: home.folder.url.appending(path: "glossaries"), withIntermediateDirectories: true)
        try home.folder.write("GLOSSARIES 2/mine.md", "mine")
        try home.folder.write("Glossaries 3", "a file")
        try FileManager.default.createSymbolicLink(atPath: home.folder.url.path + "/Glossaries 4", withDestinationPath: "/nowhere")
        let made = try await home.ours.install(at: home.place)
        #expect(made.folder.lastPathComponent == "Glossaries 5")
        #expect(home.files["GLOSSARIES 2/mine.md"] == "mine")
        #expect(home.files["Glossaries 3"] == "a file")
        #expect(home.files.keys.filter { $0.hasPrefix("glossaries/") || $0.hasPrefix("Glossaries/") }.isEmpty)
    }

    @Test(arguments: [URLError(.notConnectedToInternet) as Error, URLError(.timedOut), Trouble.noAnswer, CocoaError(.fileWriteOutOfSpace)])
    func nothingIsThereWhenItFails(error: Error) async throws {
        let home = try Home()
        home.fake.trouble = error
        await #expect(throws: Trouble(error)) { try await home.install() }
        #expect(home.files.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: home.place.path))
        home.fake.trouble = nil
        try await home.install()
        #expect(home.files.count == 2)
    }

    @Test func nothingIsThereWhenItStopsHalfway() async throws {
        let home = try Home()
        home.fake.cutOff = 200
        await #expect(throws: Trouble.noAnswer) { try await home.install() }
        #expect(!FileManager.default.fileExists(atPath: home.place.path))
    }

    @Test func aHomeThatCannotBeWrittenSaysSo() async throws {
        let home = try Home()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: home.folder.url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: home.folder.url.path) }
        await #expect(throws: Trouble.noAccess) { try await home.install() }
    }

    @Test func twoClicksMakeOneFolder() async throws {
        let home = try Home()
        let (ours, place) = (home.ours, home.place)
        home.fake.delay = .milliseconds(50)
        async let one = ours.install(at: place)
        async let two = ours.install(at: place)
        #expect(try await one.folder == (try await two.folder))
        #expect(home.files.count == 2)
        #expect(home.fake.requests.count == 1)
    }

    @Test func stoppingItLeavesNothingAndYouCanStartAgain() async throws {
        let home = try Home()
        let (ours, place) = (home.ours, home.place)
        home.fake.delay = .seconds(5)
        let task = Task { try await ours.install(at: place) }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        // A new click right after that starts anew.
        home.fake.delay = nil
        #expect(try await ours.install(at: place).count == 2)
        await #expect(throws: (any Error).self) { try await task.value }
        #expect(home.files.count == 2)
    }
}

/// Which folders the app counts as its own.
@Suite struct FoldersOfOurs {
    private let newer = ["code/swift": glossary("Swift", "Task"), "music/theory": glossary("Theory", "Chord"), "games/poker": glossary("Poker", "Fold")]

    @Test func aCopyIsYours() async throws {
        let home = try Home()
        try await home.install()
        try home.copy("Glossaries", to: "Copy")
        home.fake.glossaries = newer
        #expect(await home.ours.news(in: home.at("Copy"), checkAfter: 0) == nil)
        await #expect(throws: Trouble.noAccess) { try await home.ours.update(home.at("Copy")) }
        #expect(home.fake.requests == [OurRepo.archive])
        #expect(await home.news(after: 100) == News(new: 1, updated: 1))
    }

    @Test func aBackupYouPutBackIsUpdatedAgain() async throws {
        let home = try Home()
        try await home.install()
        try home.copy("Glossaries", to: "Backup")
        home.fake.glossaries = newer
        _ = try await home.ours.update(home.place)
        try home.write("music/theory", "mine")
        try home.folder.delete("Glossaries")
        // In its old place, and then as the only one left somewhere else.
        try home.copy("Backup", to: "Glossaries")
        #expect(await home.news() == News(new: 0, updated: 1))
        try home.folder.delete("Glossaries")
        #expect(try await home.ours.update(home.at("Backup")) == Outcome(updated: ["Swift"]))
        #expect(home.files["Backup/code/swift.md"] == glossary("Swift", "Task"))
    }

    /// Many people keep their whole home folder in git.
    @Test(arguments: ["Glossaries/.git/HEAD", ".git/HEAD", ".git"])
    func theOneItMadeStaysOursInAGitRepo(path: String) async throws {
        let home = try Home()
        try home.folder.write(path == ".git" ? path : ".git/HEAD", "x")
        try await home.install()
        if path != ".git" { try home.folder.write(path, "x") }
        home.fake.glossaries = newer
        #expect(await home.news(after: 1000) == News(new: 1, updated: 1))
        #expect(try await home.ours.update(home.place) == Outcome(added: ["Poker"], updated: ["Swift"]))
    }

    /// It has our mark, but the app cannot be sure that it is the one it made.
    @Test(arguments: ["moved", "copied", "record lost"])
    func anotherOneInAGitRepoIsYours(what: String) async throws {
        let home = try Home()
        try await home.install()
        try home.folder.write("repo/.git/HEAD", "x")
        let place = home.at("repo/Glossaries")
        if what == "copied" {
            try home.copy("Glossaries", to: "repo/Glossaries")
            try home.folder.delete("Glossaries")
        } else {
            try FileManager.default.moveItem(at: home.place, to: place)
        }
        if what == "record lost" { try FileManager.default.removeItem(at: home.records[0]) }
        home.fake.glossaries = newer
        #expect(await home.ours.news(in: place, checkAfter: 0) == nil)
        await #expect(throws: Trouble.noAccess) { try await home.ours.update(place) }
        #expect(home.fake.requests.count == 1)
    }

    /// What is the same as ours counts as ours. The rest counts as yours, also what is not there.
    @Test(arguments: [true, false]) func aRecordThatIsDamagedOrGoneIsMadeAgain(isGone: Bool) async throws {
        let home = try Home(["a/same": glossary("Same", "1"), "a/changed": glossary("Changed", "1"), "a/deleted": glossary("Deleted", "1")])
        try await home.install()
        try home.write("a/changed", "mine")
        try home.delete("a/deleted")
        if isGone { try FileManager.default.removeItem(at: home.records[0]) } else { try Data("{".utf8).write(to: home.records[0]) }

        // Still ours, also while it cannot find out more.
        home.fake.trouble = URLError(.notConnectedToInternet)
        #expect(await home.news() == News(new: 0, updated: 0))
        home.fake.trouble = nil
        #expect(await home.news() == News(new: 0, updated: 0))

        for id in ["same", "changed", "deleted", "new"] { home.fake.glossaries["a/\(id)"] = glossary(id.capitalized, "2") }
        #expect(await home.news(after: 100) == News(new: 1, updated: 1))
        #expect(try await home.ours.update(home.place) == Outcome(added: ["New"], updated: ["Same"], kept: ["Changed"], gone: ["Deleted"]))
    }

    @Test func aClickAlsoMakesTheRecordAgain() async throws {
        let home = try Home()
        try await home.install()
        try Data().write(to: home.records[0])
        #expect(try await home.ours.update(home.place) == Outcome())
        home.fake.glossaries = newer
        #expect(try await home.ours.update(home.place) == Outcome(added: ["Poker"], updated: ["Swift"]))
    }
}

/// Ours and the ones you make with your agent live in one folder.
@Suite struct OneFolderForBoth {
    private let own = glossary("Mine", "Word")

    @Test func aFolderForYourOwnIsNotCheckedUntilYouWantOurs() async throws {
        let home = try Home()
        #expect(try home.ours.makeFolder(at: home.place) == home.place)
        #expect(home.files.isEmpty)
        #expect(await home.news(after: 1000) == nil)
        #expect(home.fake.requests.isEmpty)
    }

    @Test func oursGoInTheFolderItMadeForYourOwn() async throws {
        let home = try Home()
        let folder = try home.ours.makeFolder(at: home.place)
        // Your agent was quicker, also with one that we have too.
        try home.write("food/tea", own)
        try home.write("code/swift", own)
        #expect(try await home.ours.install(in: folder) == Outcome(added: ["Theory"], kept: ["Swift"]))
        #expect(await home.ours.written == ["music/theory"])
        #expect(home.files.keys.allSatisfy { $0.hasPrefix("Glossaries/") })
        #expect(await home.news() == News(new: 0, updated: 0))

        // Yours stay yours.
        home.fake.glossaries = ["code/swift": glossary("Swift", "2"), "music/theory": glossary("Theory", "2"), "food/tea": glossary("Tea", "2")]
        #expect(try await home.ours.update(folder) == Outcome(updated: ["Theory"], kept: ["Swift", "Tea"]))
        #expect(home.text("food/tea") == own)
        #expect(home.text("code/swift") == own)
    }

    /// Anything else is not its folder to fill, or had ours before.
    @Test(arguments: ["your own", "ours, emptied", "not there", "record lost"])
    func anyOtherFolderIsLeftAlone(what: String) async throws {
        let home = try Home()
        switch what {
        case "your own": try home.write("food/tea", own)
        case "ours, emptied":
            try await home.install()
            for id in ["code/swift", "music/theory"] { try home.delete(id) }
        case "record lost":
            _ = try home.ours.makeFolder(at: home.place)
            try FileManager.default.removeItem(at: home.records[0])
        default: break
        }
        let (files, requests) = (home.files, home.fake.requests.count)
        #expect(try await home.ours.install(in: home.place) == nil)
        #expect(home.files == files)
        #expect(home.fake.requests.count == requests)
    }

    @Test func afterAFailureItStillGoesInTheSameFolder() async throws {
        let home = try Home()
        let folder = try home.ours.makeFolder(at: home.place)
        home.fake.trouble = URLError(.notConnectedToInternet)
        await #expect(throws: Trouble.offline) { try await home.ours.install(in: folder) }
        #expect(home.files.isEmpty)
        home.fake.trouble = nil
        // Now it cannot write there.
        try home.change("", mode: 0o555)
        await #expect(throws: Trouble.noAccess) { try await home.ours.install(in: folder) }
        try home.change("", mode: 0o755)
        #expect(try await home.ours.install(in: folder)?.added == ["Swift", "Theory"])
    }

    /// The other way around: ours were first.
    @Test func whatYouAddToOursIsYours() async throws {
        let home = try Home()
        try await home.install()
        try home.write("games/poker", own)
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        #expect(await home.news(after: 1000) == News(new: 0, updated: 0))
        #expect(try await home.ours.update(home.place) == Outcome(kept: ["Poker"]))
        #expect(home.text("games/poker") == own)
    }
}

@Suite struct LookingForNewOnes {
    @Test func asksOnceADayAndOnlyForTheList() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        home.fake.glossaries["code/swift"] = glossary("Swift", "Actor", "Task")
        #expect(await home.news(after: 99) == News(new: 0, updated: 0))
        #expect(home.fake.requests == [OurRepo.archive])
        // Also when the Mac was asleep at that moment.
        #expect(await home.news(after: 5000) == News(new: 1, updated: 1))
        #expect(home.fake.requests == [OurRepo.archive, OurRepo.list])
        // Still there after a restart, without asking again. Nothing changed in the folder.
        let restarted = OurGlossaries(repo: home.fake.repo, records: home.folder.base.appending(path: "Records"))
        #expect(await restarted.news(in: home.place, checkAfter: 100, now: Home.start + 5050) == News(new: 1, updated: 1))
        #expect(home.fake.requests.count == 2)
        #expect(home.files.count == 2)
    }

    @Test func aCommitThatOnlyTouchesTheAppIsNoNews() async throws {
        let home = try Home()
        try await home.install()
        home.fake.others.append(.init("app/new.md", "x"))
        #expect(await home.news(after: 100) == News(new: 0, updated: 0))
    }

    @Test func aFolderOfYourOwnIsNeverChecked() async throws {
        let home = try Home()
        try home.write("code/swift", glossary("Swift", "Mine"))
        #expect(await home.news(after: 1_000_000) == nil)
        await #expect(throws: Trouble.noAccess) { try await home.ours.update(home.place) }
        #expect(home.fake.requests.isEmpty)
        // Also not one you put in the place of ours.
        try home.folder.delete("Glossaries")
        try await home.install()
        try home.folder.delete("Glossaries")
        try home.write("code/swift", glossary("Swift", "Mine"))
        #expect(await home.news(after: 1_000_000) == nil)
    }

    @Test func aFolderYouMovedIsStillOurs() async throws {
        let home = try Home()
        try await home.install()
        try home.folder.move("Glossaries", to: "Words")
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        #expect(await home.ours.news(in: home.folder.url.appending(path: "Words"), checkAfter: 100, now: Home.start + 100) == News(new: 1, updated: 0))
        #expect(await home.news(after: 100) == nil)
    }

    @Test func aFailedCheckKeepsWhatItKnewAndTriesAgain() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        #expect(await home.news(after: 100) == News(new: 1, updated: 0))
        home.fake.trouble = URLError(.notConnectedToInternet)
        #expect(await home.news(after: 200) == News(new: 1, updated: 0))
        home.fake.trouble = nil
        home.fake.glossaries["games/chess"] = glossary("Chess", "Rook")
        #expect(await home.news(after: 201) == News(new: 2, updated: 0))
    }

    @Test func aClockThatWasWrongDoesNotStopIt() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        #expect(await home.news(after: -1_000_000) == News(new: 1, updated: 0))
    }
}

@Suite struct GettingTheLatest {
    @Test func addsNewOnesAndUpdatesUntouchedOnes() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        home.fake.glossaries["code/swift"] = glossary("Swift", "Actor", "Task")
        #expect(try await home.ours.update(home.place) == Outcome(added: ["Poker"], updated: ["Swift"]))
        #expect(home.text("games/poker") == glossary("Poker", "Fold"))
        #expect(home.text("code/swift") == glossary("Swift", "Actor", "Task"))
        #expect(home.files.count == 3)
        #expect(await home.news() == News(new: 0, updated: 0))
        #expect(try await home.ours.update(home.place) == Outcome())
        // And again with the next version.
        home.fake.glossaries["code/swift"] = glossary("Swift", "Macro")
        home.fake.glossaries["games/poker"] = glossary("Poker", "Raise")
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift", "Poker"]))
        #expect(home.text("games/poker") == glossary("Poker", "Raise"))
    }

    @Test func oneYouChangedStaysYours() async throws {
        let home = try Home()
        try await home.install()
        try home.write("code/swift", "mine")
        #expect(try await home.ours.update(home.place) == Outcome())
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        #expect(await home.news(after: 100) == News(new: 0, updated: 0))
        for _ in 1...2 { #expect(try await home.ours.update(home.place) == Outcome(kept: ["Swift"])) }
        #expect(home.text("code/swift") == "mine")
        // Back to how it was, so it can be updated again.
        try home.write("code/swift", glossary("Swift", "Actor"))
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"]))
    }

    @Test func oneYouDeletedStaysAway() async throws {
        let home = try Home()
        try await home.install()
        try home.delete("code/swift")
        #expect(try await home.ours.update(home.place) == Outcome())
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        #expect(await home.news(after: 100) == News(new: 0, updated: 0))
        #expect(try await home.ours.update(home.place) == Outcome(gone: ["Swift"]))
        #expect(home.files.count == 1)
        // A whole area too.
        try home.folder.delete("Glossaries/music")
        #expect(try await home.ours.update(home.place) == Outcome(gone: ["Swift"]))
        #expect(home.files.isEmpty)
    }

    @Test func oneYouRenamedIsYours() async throws {
        let home = try Home()
        try await home.install()
        try home.folder.move("Glossaries/code/swift.md", to: "Glossaries/code/apple.md")
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        #expect(try await home.ours.update(home.place) == Outcome(gone: ["Swift"]))
        #expect(home.text("code/apple") == glossary("Swift", "Actor"))
        #expect(home.text("code/swift") == nil)
    }

    @Test func oneYouMadeWithTheSameNameStaysYours() async throws {
        let home = try Home()
        try await home.install()
        try home.write("Games/Poker", "mine")
        try home.write("games/chess", glossary("Chess", "Rook"))
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        home.fake.glossaries["games/chess"] = glossary("Chess", "Rook")
        #expect(await home.news(after: 100) == News(new: 0, updated: 0))
        #expect(try await home.ours.update(home.place) == Outcome(kept: ["Poker"]))
        #expect(home.text("Games/Poker") == "mine")
        // The very same text counts as ours from now on.
        home.fake.glossaries["games/chess"] = glossary("Chess", "Pawn")
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Chess"], kept: ["Poker"]))
    }

    @Test func oneWeDroppedIsNotDeleted() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["code/swift"] = nil
        #expect(await home.news(after: 100) == News(new: 0, updated: 0))
        #expect(try await home.ours.update(home.place) == Outcome())
        #expect(home.text("code/swift") == glossary("Swift", "Actor"))
        // It comes back changed.
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"]))
    }

    @Test func oneWeMovedStaysWhereYouHaveIt() async throws {
        let home = try Home()
        try await home.install()
        try home.delete("music/theory")
        home.fake.glossaries["apple/swift"] = home.fake.glossaries.removeValue(forKey: "code/swift")
        home.fake.glossaries["sound/theory"] = home.fake.glossaries.removeValue(forKey: "music/theory")
        #expect(await home.news(after: 100) == News(new: 0, updated: 0))
        // Changed after the move: yours gets it in its own place, and the one you deleted stays away.
        home.fake.glossaries["apple/swift"] = glossary("Swift", "Task")
        home.fake.glossaries["sound/theory"] = glossary("Theory", "Scale")
        #expect(await home.news(after: 200) == News(new: 0, updated: 1))
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"], gone: ["Theory"]))
        #expect(home.files == ["Glossaries/code/swift.md": glossary("Swift", "Task")])
    }

    @Test func linksAndLockedFilesAreLeftAlone() async throws {
        let home = try Home(["a/link": glossary("Link", "x"), "a/locked": glossary("Locked", "x"), "b/one": glossary("One", "x")])
        try await home.install()
        try home.folder.move("Glossaries/a/link.md", to: "elsewhere.md")
        try FileManager.default.createSymbolicLink(at: home.place.appending(path: "a/link.md"), withDestinationURL: home.folder.url.appending(path: "elsewhere.md"))
        try home.folder.move("Glossaries/b", to: "outside")
        try FileManager.default.createSymbolicLink(at: home.place.appending(path: "b"), withDestinationURL: home.folder.url.appending(path: "outside"))
        let locked = home.place.appending(path: "a/locked.md").path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked) }
        for id in ["a/link", "a/locked", "b/one", "b/two"] { home.fake.glossaries[id] = glossary("New", id) }
        #expect(try await home.ours.update(home.place).kept.count == 4)
        #expect(home.files["elsewhere.md"] == glossary("Link", "x"))
        #expect(home.files["outside/one.md"] == glossary("One", "x"))
        #expect(home.files["outside/two.md"] == nil)
    }

    /// In one step, and in two for a disk that cannot do that. Whatever is there now and is not certainly ours goes back.
    @Test(arguments: [true, false], ["saved", "locked", "unreadable", "link", "folder"])
    func whatYouDoInTheLastMomentStays(inOneStep: Bool, what: String) throws {
        let folder = try TestFolder(), files = FileManager.default
        let (yours, ours) = (folder.url.appending(path: "yours.md"), folder.url.appending(path: "ours.md"))
        try folder.write("ours.md", "new")
        switch what {
        case "link":
            try folder.write("elsewhere.md", "old")
            try files.createSymbolicLink(at: yours, withDestinationURL: folder.url.appending(path: "elsewhere.md"))
        case "folder": try folder.write("yours.md/precious.txt", "precious")
        default: try folder.write("yours.md", what == "saved" ? "just saved" : "old")
        }
        if what == "locked" { try files.setAttributes([.posixPermissions: 0o444], ofItemAtPath: yours.path) }
        if what == "unreadable" { try files.setAttributes([.posixPermissions: 0], ofItemAtPath: yours.path) }
        let before = try files.attributesOfItem(atPath: yours.path)[.systemFileNumber] as? Int
        let trade: OurGlossaries.Trade = inOneStep ? OurGlossaries.trade : cannotTrade
        #expect(try OurGlossaries.swap(ours, with: yours, ifStill: [Data("old".utf8).gitHash], trade) == .kept)
        #expect(try files.attributesOfItem(atPath: yours.path)[.systemFileNumber] as? Int == before)
    }

    @Test func tagsYouGaveAFileStay() async throws {
        let home = try Home()
        try await home.install()
        var file = home.place.appending(path: "code/swift.md")
        try (file as NSURL).setResourceValue(["Red"], forKey: .tagNamesKey)
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"]))
        file.removeAllCachedResourceValues()
        #expect(try file.resourceValues(forKeys: [.tagNamesKey]).tagNames == ["Red"])
    }

    @Test(arguments: [URLError(.networkConnectionLost) as Error, CocoaError(.fileWriteOutOfSpace), POSIXError(.ENOSPC)])
    func nothingChangesWhenItFails(error: Error) async throws {
        let home = try Home()
        try await home.install()
        let before = home.files
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        home.fake.trouble = error
        await #expect(throws: Trouble(error)) { try await home.ours.update(home.place) }
        #expect(home.files == before)
        home.fake.trouble = nil
        home.fake.cutOff = 300
        await #expect(throws: Trouble.noAnswer) { try await home.ours.update(home.place) }
        #expect(home.files == before)
        home.fake.cutOff = nil
        #expect(try await home.ours.update(home.place) == Outcome(added: ["Poker"]))
    }

    @Test func aPartThatCannotBeWrittenIsNamedAndTriedAgain() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        try home.change("code", mode: 0o555)
        #expect(try await home.ours.update(home.place) == Outcome(added: ["Poker"], failed: ["Swift"]))
        #expect(home.text("code/swift") == glossary("Swift", "Actor"))
        #expect(await home.news() == News(new: 0, updated: 1))
        // Nothing worked at all.
        await #expect(throws: Trouble.noAccess) { try await home.ours.update(home.place) }
        try home.change("code", mode: 0o755)
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"]))
    }

    @Test func aFileYouMadeReadOnlyIsLeftAlone() async throws {
        let home = try Home()
        try await home.install()
        try home.change("code/swift.md", mode: 0o444)
        try home.change("music/theory.md", mode: 0o600)
        home.fake.glossaries = ["code/swift": glossary("Swift", "Task"), "music/theory": glossary("Theory", "Scale")]
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Theory"], kept: ["Swift"]))
        #expect(home.text("code/swift") == glossary("Swift", "Actor"))
        let mode = try FileManager.default.attributesOfItem(atPath: home.place.path + "/music/theory.md")[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }

    /// You save in the last moment, and after that the disk does not trade anymore.
    @Test func whatCannotGoBackIsKeptAndNamed() async throws {
        let count = Count()
        let home = try Home(trade: { new, old in
            if count.next() > 1 { throw POSIXError(.EIO) }
            try Data("just saved".utf8).write(to: old)
            try OurGlossaries.trade(new, old)
        })
        try await home.install()
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        let outcome = try await home.ours.update(home.place)
        #expect(outcome.updated.isEmpty)
        let aside = try #require(outcome.aside.first)
        #expect(try String(contentsOf: aside, encoding: .utf8) == "just saved")
        try FileManager.default.removeItem(at: aside.deletingLastPathComponent().deletingLastPathComponent())
    }

    /// Many external disks cannot trade two files.
    @Test func aDiskThatCannotTradeDoesItInTwoSteps() async throws {
        let home = try Home(trade: cannotTrade)
        try await home.install()
        try home.write("music/theory", "mine")
        home.fake.glossaries = ["code/swift": glossary("Swift", "Task"), "music/theory": glossary("Theory", "Scale")]
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"], kept: ["Theory"]))
        #expect(home.text("code/swift") == glossary("Swift", "Task"))
        #expect(home.text("music/theory") == "mine")
    }

    /// On such a disk the app quit between the two steps, so the glossary is gone. You did not delete it.
    @Test func quittingBetweenTheTwoStepsBringsItBack() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        var record = try #require(Record(of: home.place.resolvingSymlinksInPath(), in: home.folder.base.appending(path: "Records")))
        record.latest = home.fake.glossaries.mapValues { Data($0.utf8).gitHash }
        record.replacing = ["code/swift"]
        try record.save(in: home.folder.base.appending(path: "Records"))
        try home.delete("code/swift")
        #expect(await home.news() == News(new: 1, updated: 0))
        #expect(try await home.ours.update(home.place) == Outcome(added: ["Swift"]))
        // From now on it stays away when you delete it.
        try home.delete("code/swift")
        #expect(await home.news() == News(new: 0, updated: 0))
    }

    /// The app quit after it wrote down what it was about to do, with only some of it done.
    @Test func quittingHalfwayIsSortedOutLater() async throws {
        let home = try Home(["a/done": glossary("Done", "1"), "a/not": glossary("Not", "1"), "a/mine": glossary("Mine", "1")])
        try await home.install()
        let next = ["a/done", "a/not", "a/mine", "a/new", "a/later"].reduce(into: [:]) { $0[$1] = glossary($1, "2") }
        var record = try #require(Record(of: home.place.resolvingSymlinksInPath(), in: home.folder.base.appending(path: "Records")))
        record.latest = next.mapValues { Data($0.utf8).gitHash }
        try record.save(in: home.folder.base.appending(path: "Records"))
        try home.write("a/done", next["a/done"]!)
        try home.write("a/new", next["a/new"]!)
        try home.write("a/mine", "mine")

        home.fake.glossaries = next
        #expect(await home.news(after: 100) == News(new: 1, updated: 1))
        // The ones it had done count as ours, so you can still delete or change them.
        try home.delete("a/new")
        for id in next.keys { home.fake.glossaries[id] = glossary(id, "3") }
        let outcome = try await home.ours.update(home.place)
        #expect(outcome == Outcome(added: ["a/later"], updated: ["a/done", "a/not"], kept: ["a/mine"], gone: ["a/new"]))
        #expect(home.text("a/mine") == "mine")
    }

    @Test func twoClicksDoItOnce() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        let (ours, place) = (home.ours, home.place)
        async let one = ours.update(place)
        async let two = ours.update(place)
        let outcomes = [try await one, try await two]
        #expect(outcomes.contains(Outcome(added: ["Poker"])))
        #expect(outcomes.contains(Outcome()))
        #expect(home.files.count == 3)
    }

    @Test func nothingIsLeftInYourFolder() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        _ = try await home.ours.update(home.place)
        #expect(Set(home.files.keys) == ["Glossaries/code/swift.md", "Glossaries/music/theory.md"])
        #expect(home.records.count == 1)
    }
}

private let cannotTrade: OurGlossaries.Trade = { _, _ in throw POSIXError(.ENOTSUP) }

private final class Count: @unchecked Sendable {
    private var count = 0
    func next() -> Int { count += 1; return count }
}
