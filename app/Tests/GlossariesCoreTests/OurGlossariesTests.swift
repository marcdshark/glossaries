import Foundation
import Testing
@testable import GlossariesCore

/// A home folder with nothing in it, and a repo to install from.
private struct Home {
    let folder: TestFolder
    let fake: FakeRepo
    let ours: OurGlossaries
    static let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    init(_ glossaries: [String: String] = ["code/swift": glossary("Swift", "Actor"), "music/theory": glossary("Theory", "Chord")]) throws {
        folder = try TestFolder()
        fake = FakeRepo(glossaries)
        ours = OurGlossaries(repo: fake.repo, records: folder.base.appending(path: "Records"))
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

    @Test func stoppingItLeavesNothing() async throws {
        let home = try Home()
        let (ours, place) = (home.ours, home.place)
        home.fake.delay = .seconds(5)
        let task = Task { try await ours.install(at: place) }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await #expect(throws: (any Error).self) { try await task.value }
        #expect(!FileManager.default.fileExists(atPath: home.place.path))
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

    /// In one step, and in two for a disk that cannot do that.
    @Test(arguments: [true, false])
    func whatYouSaveInTheLastMomentStays(inOneStep: Bool) throws {
        let folder = try TestFolder()
        try folder.write("yours.md", "just saved")
        try folder.write("ours.md", "new")
        let (yours, ours) = (folder.url.appending(path: "yours.md"), folder.url.appending(path: "ours.md"))
        func trade(ifStill text: String) throws -> Bool {
            let hash = Data(text.utf8).gitHash
            return inOneStep ? try OurGlossaries.swap(ours, with: yours, ifStill: hash) : try OurGlossaries.replace(yours, with: ours, ifStill: hash)
        }
        #expect(try !trade(ifStill: "old"))
        #expect(try String(contentsOf: yours, encoding: .utf8) == "just saved")
        #expect(try trade(ifStill: "just saved"))
        #expect(try String(contentsOf: yours, encoding: .utf8) == "new")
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

    @Test func aPartThatCannotBeWrittenIsTriedAgain() async throws {
        let home = try Home()
        try await home.install()
        home.fake.glossaries["games/poker"] = glossary("Poker", "Fold")
        home.fake.glossaries["code/swift"] = glossary("Swift", "Task")
        let area = home.place.appending(path: "code").path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: area)
        await #expect(throws: Trouble.noAccess) { try await home.ours.update(home.place) }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: area)
        #expect(home.text("code/swift") == glossary("Swift", "Actor"))
        #expect(home.text("games/poker") == glossary("Poker", "Fold"))
        #expect(await home.news() == News(new: 0, updated: 1))
        #expect(try await home.ours.update(home.place) == Outcome(updated: ["Swift"]))
    }

    /// The app quit after it wrote down what it was about to do, with only some of it done.
    @Test func quittingHalfwayIsSortedOutLater() async throws {
        let home = try Home(["a/done": glossary("Done", "1"), "a/not": glossary("Not", "1"), "a/mine": glossary("Mine", "1")])
        try await home.install()
        let next = ["a/done", "a/not", "a/mine", "a/new", "a/later"].reduce(into: [:]) { $0[$1] = glossary($1, "2") }
        var record = try #require(Record(of: home.place, in: home.folder.base.appending(path: "Records")))
        record.pending = next.reduce(into: [:]) { $0[$1.key] = .init(hash: Data($1.value.utf8).gitHash, place: $1.key) }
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
