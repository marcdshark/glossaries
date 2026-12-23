import Foundation
import Testing
@testable import GlossariesCore

extension Setup {
    /// You quit the app and open it again.
    fileprivate func reopened(isAllowed: Bool) -> Setup {
        var next = Setup(saved: saved, isAllowed: isAllowed)
        next.allowed(isAllowed)
        return next
    }

    fileprivate static func new(isAllowed: Bool = false) -> Setup {
        var setup = Setup(saved: [:], isAllowed: isAllowed)
        setup.allowed(isAllowed)
        return setup
    }

    /// You use your key, and see a glossary long enough to read it.
    fileprivate mutating func finish() {
        dictates(true, hasGlossaries: true)
        triedLongEnough()
    }

    /// Someone who took ours and came as far as this.
    fileprivate static func at(_ step: Step) -> Setup {
        var setup = new()
        if step == .glossaries { return setup }
        setup.choose(.ours)
        if step == .key { return setup }
        setup.next()
        if step == .tryIt { setup.allowed(true) }
        return setup
    }
}

@Suite struct TheFourSteps {
    @Test func fromNothingToYourFirstGlossary() {
        var setup = Setup.new()
        #expect(setup.step == .glossaries)
        setup.choose(.ours)
        #expect(setup.step == .key)
        setup.next()
        #expect(setup.step == .permission)
        setup.allowed(true)
        #expect(setup.step == .tryIt)
        setup.finish()
        #expect(setup.step == nil)
    }

    /// First you paste the message to your agent.
    @Test func yourOwnWaitsUntilYouGoOn() {
        var setup = Setup.new()
        setup.next()
        #expect(setup.step == .glossaries)
        setup.choose(.own)
        #expect(setup.step == .glossaries)
        setup.next()
        #expect(setup.step == .key)
    }

    @Test func aFolderYouHaveCountsOnceThereAreGlossariesInIt() {
        var setup = Setup.new()
        setup.looked(hasGlossaries: true, isThere: true)
        #expect(setup.step == .glossaries)
        setup.choose(.folder)
        setup.looked(hasGlossaries: false, isThere: true)
        #expect(setup.step == .glossaries)
        setup.looked(hasGlossaries: true, isThere: true)
        #expect(setup.step == .key)
    }

    /// Pressing the key before there is anything to show is no reason to call it done.
    @Test func itIsOnlyDoneOnceYouSeeAGlossary() {
        var setup = Setup.at(.tryIt)
        setup.dictates(true, hasGlossaries: false)
        #expect(!setup.isTrying)
        setup.triedLongEnough()
        #expect(setup.step == .tryIt)
        setup.finish()
        #expect(setup.step == nil)
        #expect(!setup.isTrying)
    }

    /// Holding the key for a blink, or pressing it twice quickly. You could not read a thing.
    @Test func aVeryShortPressDoesNotCount() {
        var setup = Setup.at(.tryIt)
        setup.dictates(true, hasGlossaries: true)
        #expect(setup.isTrying)
        #expect(setup.step == .tryIt)
        setup.dictates(false, hasGlossaries: true)
        #expect(!setup.isTrying)
        // The time you got was for the press before.
        setup.triedLongEnough()
        #expect(setup.step == .tryIt)
        #expect(setup.reopened(isAllowed: true).step == .tryIt)
    }

    @Test func tryingStopsWithTheStep() {
        var setup = Setup.at(.tryIt)
        setup.dictates(true, hasGlossaries: true)
        setup.allowed(false)
        #expect(!setup.isTrying)
        setup.triedLongEnough()
        #expect(setup.step == .permission)
    }

    @Test(arguments: [Setup.Step.glossaries, .key, .permission]) func dictatingDoesNotSkipAStep(step: Setup.Step) {
        var setup = Setup.at(step)
        setup.dictates(true, hasGlossaries: true)
        #expect(!setup.isTrying)
        setup.triedLongEnough()
        #expect(setup.step == step)
    }

    @Test func aPermissionYouAlreadyGaveIsNotAsked() {
        var setup = Setup.new(isAllowed: true)
        #expect(setup.step == .glossaries)
        setup.choose(.ours)
        setup.next()
        #expect(setup.step == .tryIt)
    }

    /// Something went wrong with the first choice, and you make another one from there.
    @Test func anotherChoiceLaterDoesNotTakeYouBack() {
        var setup = Setup.at(.tryIt)
        setup.choose(.folder)
        #expect(setup.choice == .folder)
        setup.looked(hasGlossaries: true, isThere: true)
        #expect(setup.step == .tryIt)
    }
}

@Suite struct GoingBack {
    @Test func toTheStartAndForwardAgain() {
        var setup = Setup.at(.permission)
        setup.back()
        #expect(setup.step == .key)
        setup.back()
        #expect(setup.step == .glossaries)
        #expect(!setup.canGoBack)
        // What is in the folder does not push you on again.
        setup.looked(hasGlossaries: true, isThere: true)
        #expect(setup.step == .glossaries)
        setup.choose(.ours)
        setup.next()
        #expect(setup.step == .permission)
    }

    /// There is nothing to do anymore where you gave the permission.
    @Test func skipsThePermissionYouGave() {
        var setup = Setup.at(.tryIt)
        setup.back()
        #expect(setup.step == .key)
        setup.next()
        #expect(setup.step == .tryIt)
    }

    @Test func toTheMessageForYourAgentAndThenTheChoices() {
        var setup = Setup.new()
        setup.choose(.own)
        setup.next()
        setup.back()
        #expect(setup.step == .glossaries)
        #expect(setup.choice == .own)
        #expect(setup.canGoBack)
        setup.back()
        #expect(setup.choice == nil)
        #expect(!setup.canGoBack)
    }

    @Test func aFolderYouHaveDoesNotPushYouOnAgain() {
        var setup = Setup.new()
        setup.choose(.folder)
        setup.looked(hasGlossaries: true, isThere: true)
        setup.back()
        setup.looked(hasGlossaries: true, isThere: true)
        #expect(setup.step == .glossaries)
    }

    @Test func notOnceItIsDone() {
        var setup = Setup.at(.tryIt)
        setup.finish()
        #expect(!setup.canGoBack)
        setup.back()
        #expect(setup.step == nil)
    }
}

@Suite struct QuittingHalfway {
    @Test(arguments: Setup.Step.allCases) func continuesAtTheSameStep(step: Setup.Step) {
        let setup = Setup.at(step)
        let next = setup.reopened(isAllowed: step == .tryIt)
        #expect(next.step == step)
        #expect(next.choice == setup.choice)
    }

    @Test func alsoWhileYourAgentWorks() {
        var setup = Setup.new()
        setup.choose(.own)
        #expect(setup.reopened(isAllowed: false).step == .glossaries)
        #expect(setup.reopened(isAllowed: false).choice == .own)
    }

    /// So the ones that were there already do not count as made by your agent.
    @Test func remembersWhatYouHadUntilItIsDone() {
        var setup = Setup.new()
        #expect(setup.had == nil)
        setup.choose(.own, having: ["food/tea"])
        setup.next()
        setup.allowed(true)
        #expect(setup.reopened(isAllowed: true).had == ["food/tea"])
        var other = setup
        other.choose(.ours)
        #expect(other.reopened(isAllowed: true).had == nil)
        setup.next()
        setup.finish()
        #expect(setup.reopened(isAllowed: true).had == nil)
    }

    /// macOS quits and reopens the app when you allow it.
    @Test func afterMacOSReopenedItYouTryIt() {
        #expect(Setup.at(.permission).reopened(isAllowed: true).step == .tryIt)
        #expect(!Setup.at(.permission).reopened(isAllowed: false).isBroken)
    }

    @Test func onceDoneItNeverComesBack() {
        var setup = Setup.at(.tryIt)
        setup.finish()
        #expect(setup.reopened(isAllowed: true).step == nil)
        #expect(setup.reopened(isAllowed: false).step == nil)
    }

    private func library(_ folder: TestFolder) -> Library {
        var library = Library(settle: 0, patience: 0)
        _ = library.take(folder.contents, at: 0)
        return library
    }

    /// You asked for ours and quit before they were there.
    @Test func theDownloadGoesOn() throws {
        let folder = try TestFolder(), empty = library(folder)
        for step in [Setup.Step.key, .permission, .tryIt] {
            #expect(Setup.at(step).isStillGetting(empty, isFirstFolder: true))
            // In the folder it made for your own.
            #expect(Setup.at(step).isStillGetting(empty, isFirstFolder: false))
        }
        #expect(!Setup.at(.glossaries).isStillGetting(empty, isFirstFolder: true))
        try folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(!Setup.at(.key).isStillGetting(library(folder), isFirstFolder: false))
    }

    /// They may come back, so there is no second folder.
    @Test func aFolderThatDisappearedIsNotDownloadedAgain() throws {
        let folder = try TestFolder()
        try folder.write("food/tea.md", glossary("Tea", "Steep"))
        try FileManager.default.moveItem(at: folder.url, to: folder.base.appending(path: "away"))
        #expect(!Setup.at(.tryIt).isStillGetting(library(folder), isFirstFolder: false))
    }

    @Test func onlyOursAreDownloaded() throws {
        var setup = Setup.new()
        setup.choose(.own)
        setup.next()
        #expect(!setup.isStillGetting(library(try TestFolder()), isFirstFolder: false))
    }

    /// The step stays. What the panel says about the folder is about the folder.
    @Test func aFolderThatDisappearsHalfway() {
        var setup = Setup.at(.tryIt)
        setup.looked(hasGlossaries: false, isThere: true)
        setup.dictates(true, hasGlossaries: false)
        #expect(setup.reopened(isAllowed: true).step == .tryIt)
        setup.looked(hasGlossaries: true, isThere: true)
        setup.finish()
        #expect(setup.step == nil)
    }
}

@Suite struct ThePermission {
    @Test func neverGivenIsNotBroken() {
        for step in Setup.Step.allCases where step != .tryIt { #expect(!Setup.at(step).isBroken) }
    }

    @Test func takenAwayAndGivenAgainDuringSetup() {
        var setup = Setup.at(.tryIt)
        #expect(!setup.isBroken)
        setup.allowed(false)
        #expect(setup.step == .permission)
        #expect(setup.isBroken)
        #expect(setup.reopened(isAllowed: false).isBroken)
        setup.allowed(true)
        #expect(setup.step == .tryIt)
        #expect(!setup.isBroken)
    }

    /// Such as after an update. It says so, but it is no new setup.
    @Test func takenAwayAndGivenAgainAfterSetup() {
        var setup = Setup.at(.tryIt)
        setup.finish()
        setup = setup.reopened(isAllowed: false)
        #expect(setup.step == nil)
        #expect(setup.isBroken)
        setup.allowed(true)
        #expect(setup.step == nil)
        #expect(!setup.isBroken)
    }

    @Test(arguments: [Setup.Step.glossaries, .key]) func doesNotInterruptAnEarlierStep(step: Setup.Step) {
        var setup = Setup.at(step)
        for isAllowed in [true, false, true] {
            setup.allowed(isAllowed)
            #expect(setup.step == step)
        }
    }
}

/// You want to make your own, and the folder for it is gone. It may come back, so the app makes no other one.
@Suite struct TheFolderForYourOwnIsGone {
    @Test(arguments: [Setup.Step.glossaries, .tryIt]) func saysSoAndLetsYouComeBack(step: Setup.Step) {
        var setup = Setup.at(step)
        let before = setup
        setup.lost()
        #expect(setup.isLost)
        #expect(setup.step == step)
        #expect(setup.canGoBack)
        setup.back()
        #expect(setup == before)
    }

    @Test func anotherChoiceOrTheFolderItselfEndsIt() {
        var setup = Setup.new()
        setup.lost()
        setup.choose(.folder)
        #expect(!setup.isLost)
        setup.lost()
        setup.looked(hasGlossaries: false, isThere: false)
        #expect(setup.isLost)
        setup.looked(hasGlossaries: false, isThere: true)
        #expect(!setup.isLost)
        #expect(setup.step == .glossaries)
    }

    @Test func isNoPartOfTheSetupOnceItIsDone() {
        var setup = Setup(saved: ["setupStep": "done"], isAllowed: true)
        setup.lost()
        #expect(!setup.isLost)
    }
}

/// macOS may say no while it does let the app listen. Trying it tells, but that may make macOS ask for the permission.
@Suite struct TryingToListen {
    @Test(arguments: [Setup.Step.glossaries, .key, .permission]) func notBeforeYouAskedForIt(step: Setup.Step) {
        #expect(!Setup.at(step).mayTry)
        #expect(!Setup.at(step).reopened(isAllowed: false).mayTry)
    }

    @Test func onceYouAskedAlsoAfterMacOSReopenedTheApp() {
        var setup = Setup.at(.permission)
        setup.asked()
        #expect(setup.hasAsked)
        #expect(setup.mayTry)
        let next = setup.reopened(isAllowed: false)
        #expect(next.step == .permission)
        #expect(next.hasAsked)
        #expect(next.mayTry)
    }

    @Test func whenItWorkedBefore() {
        #expect(Setup.at(.tryIt).reopened(isAllowed: false).mayTry)
        #expect(Setup(saved: ["isSettingUp": false], isAllowed: false).mayTry)
    }
}

/// The app before it had this setup saved other things.
@Suite struct AfterTheUpdate {
    private static let folder = "/Users/sam/notes"

    /// The settings of someone who uses it every day. The key and the mode are only saved once you change them.
    @Test(arguments: [
        ["folder": folder, "keyCode": 62, "mode": "press", "isSettingUp": false, "recentUsed": ["food/tea"]],
        ["folder": folder, "keyCode": 62, "isSettingUp": 0, "recentUsed": ["food/tea"], "width": 699, "height": 416],
        ["folder": folder, "keyCode": 62, "mode": "hold"],
        ["isSettingUp": false],
    ] as [[String: any Sendable]])
    func whoUsedItNeverSeesTheSetup(saved: [String: any Sendable]) {
        var setup = Setup(saved: saved, isAllowed: true)
        #expect(setup.step == nil)
        setup.allowed(true)
        #expect(setup.step == nil)
        #expect(!setup.isBroken)
        // Also not the next time, or when the permission is gone by then.
        #expect(setup.reopened(isAllowed: true).step == nil)
        #expect(setup.reopened(isAllowed: false).step == nil)
        #expect(setup.reopened(isAllowed: false).isBroken)
    }

    /// The update itself is what broke the permission. The app before it then went back to setting up.
    @Test(arguments: [false, true]) func whenTheUpdateBreaksThePermissionItSaysSo(wasAsking: Bool) {
        var setup = Setup(saved: ["folder": Self.folder, "keyCode": 62, "isSettingUp": wasAsking, "recentUsed": ["food/tea"]], isAllowed: false)
        setup.allowed(false)
        #expect(setup.step == nil)
        #expect(setup.isBroken)
        setup.allowed(true)
        #expect(setup.step == nil)
    }

    /// Goes on with what is missing.
    @Test func whoWasStillSettingItUp() {
        func step(_ saved: [String: Any]) -> Setup.Step? { Setup(saved: saved.merging(["isSettingUp": true]) { $1 }, isAllowed: false).step }
        #expect(step([:]) == .glossaries)
        #expect(step(["folder": Self.folder]) == .key)
        #expect(step(["folder": Self.folder, "keyCode": 62]) == .permission)
    }
}
