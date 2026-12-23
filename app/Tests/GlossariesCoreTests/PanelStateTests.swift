import Testing
@testable import GlossariesCore

private let fn: UInt16 = 63
private let rightOption: UInt16 = 61
private let shift: UInt16 = 56
private let leftArrow: UInt16 = 123
private let globe: UInt16 = 179
private let f5: UInt16 = 96
private let d: UInt16 = 2

extension PanelState {
    fileprivate mutating func down(_ code: UInt16, _ modifiers: Modifiers = [], isRepeat: Bool = false) {
        handle(.keyDown(code, modifiers, isRepeat: isRepeat))
    }
    fileprivate mutating func tap(_ code: UInt16, _ modifiers: Modifiers = []) {
        down(code, modifiers)
        handle(.keyUp(code))
    }
}

@Suite struct PressMode {
    @Test(arguments: [fn, rightOption, f5]) func eachPressSwitches(code: UInt16) {
        var panel = PanelState(key: DictationKey(code: code), mode: .press)
        #expect(panel.appearance == .hidden)
        panel.tap(code)
        #expect(panel.appearance == .solid)
        panel.tap(code)
        #expect(panel.appearance == .hidden)
    }

    @Test func keyRepeatCountsAsOnePress() {
        var panel = PanelState(key: DictationKey(code: f5), mode: .press)
        panel.down(f5)
        for _ in 0..<5 { panel.down(f5, isRepeat: true) }
        panel.handle(.keyUp(f5))
        #expect(panel.appearance == .solid)
    }

    @Test func otherKeysDoNothing() {
        var panel = PanelState(key: DictationKey(code: rightOption), mode: .press)
        panel.tap(58) // left Option
        panel.tap(d)
        #expect(panel.appearance == .hidden)
    }

    @Test func combinationDoesNotOpenOrClose() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        func arrowWithFn(_ panel: inout PanelState) {
            panel.down(fn)
            panel.down(leftArrow, .fn)
            panel.handle(.keyUp(leftArrow))
            panel.handle(.keyUp(fn))
        }
        arrowWithFn(&panel)
        #expect(panel.appearance == .hidden)
        panel.tap(fn)
        arrowWithFn(&panel)
        #expect(panel.appearance == .solid)
        panel.tap(fn)
        #expect(panel.appearance == .hidden)
    }

    @Test func combinationWithAnotherModifierOrAClickIsNotAPress() {
        var panel = PanelState(key: DictationKey(code: rightOption), mode: .press)
        panel.down(rightOption, .shift) // Shift was already down
        panel.handle(.keyUp(rightOption))
        #expect(panel.appearance == .hidden)
        panel.down(rightOption)
        panel.down(shift, .option)
        panel.handle(.keyUp(rightOption))
        #expect(panel.appearance == .hidden)
        panel.down(rightOption)
        panel.handle(.otherInput)
        panel.handle(.keyUp(rightOption))
        #expect(panel.appearance == .hidden)
    }

    @Test func modifierAddedToAKeyAlreadyHeldIsNotAPress() {
        var panel = PanelState(key: DictationKey(code: rightOption), mode: .press)
        panel.down(leftArrow, .fn)
        panel.down(rightOption)
        panel.down(leftArrow, [.option, .fn], isRepeat: true)
        panel.handle(.keyUp(rightOption))
        #expect(panel.appearance == .hidden)
    }

    @Test func globeEventFromFnItselfIsNotACombination() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.down(fn)
        panel.down(globe, .fn)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .solid)
    }

    @Test func closeThenNextPressOpens() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.tap(fn)
        panel.handle(.close)
        #expect(panel.appearance == .hidden)
        panel.tap(fn)
        #expect(panel.appearance == .solid)
    }

    @Test func openedByHandStaysUntilDictationEnds() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.handle(.open)
        #expect(panel.appearance == .solid)
        panel.tap(fn)
        #expect(panel.appearance == .solid)
        panel.tap(fn)
        #expect(panel.appearance == .hidden)
    }

    @Test func combinationAsDictationKey() {
        var panel = PanelState(key: DictationKey(code: d, modifiers: [.control, .option]), mode: .press)
        panel.tap(d)
        panel.tap(d, .control)
        #expect(panel.appearance == .hidden)
        panel.tap(d, [.control, .option])
        #expect(panel.appearance == .solid)
    }

    @Test func functionKeysCarryAnFnFlagWeIgnore() {
        var panel = PanelState(key: DictationKey(code: f5), mode: .press)
        panel.tap(f5, .fn)
        #expect(panel.appearance == .solid)
        panel = PanelState(key: DictationKey(code: d, modifiers: .fn), mode: .press)
        panel.tap(d)
        #expect(panel.appearance == .hidden)
        panel.tap(d, .fn)
        #expect(panel.appearance == .solid)
    }
}

@Suite struct HoldMode {
    @Test func modifierOpensOnceHeldAndClosesOnRelease() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.down(fn)
        #expect(panel.appearance == .hidden)
        #expect(panel.isWaitingForHold)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .solid)
        #expect(!panel.isWaitingForHold)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    @Test func normalKeyOpensAtOnce() {
        var panel = PanelState(key: DictationKey(code: f5), mode: .hold)
        panel.down(f5)
        #expect(panel.appearance == .solid)
        panel.down(f5, isRepeat: true)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(f5))
        #expect(panel.appearance == .hidden)
    }

    @Test func combinationNeverOpens() {
        var panel = PanelState(key: DictationKey(code: rightOption), mode: .hold)
        panel.down(rightOption)
        panel.down(d, .option)
        #expect(!panel.isWaitingForHold)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .hidden)
        panel.handle(.keyUp(rightOption))
        #expect(panel.appearance == .hidden)
    }

    @Test func modifierAddedToAKeyAlreadyHeldNeverOpens() {
        var panel = PanelState(key: DictationKey(code: rightOption), mode: .hold)
        panel.down(leftArrow, .fn)
        panel.down(rightOption)
        panel.down(leftArrow, [.option, .fn], isRepeat: true)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .hidden)
    }

    @Test func clickScrollOrMediaKeyBeforeItOpensIsACombination() {
        var panel = PanelState(key: DictationKey(code: rightOption), mode: .hold)
        panel.down(rightOption)
        panel.handle(.otherInput)
        #expect(!panel.isWaitingForHold)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .hidden)
    }

    @Test func quickTapDoesNotOpen() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.tap(fn)
        #expect(!panel.isWaitingForHold)
        #expect(panel.appearance == .hidden)
    }

    @Test func typingClickingAndScrollingWhileTalkingChangesNothing() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        panel.down(d, .fn)
        panel.down(d, .fn, isRepeat: true)
        panel.handle(.otherInput)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    @Test func closeWhileHeldThenNextHoldOpens() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        panel.handle(.close)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .solid)
    }

    /// While you choose another key, the app does not tell that you let go of this one.
    @Test func aHoldEndsWhenKeysAreNoLongerHeard() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.down(fn)
        panel.handle(.keysIgnored)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .hidden)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .solid)
        panel.handle(.keysIgnored)
        #expect(panel.appearance == .hidden)
        #expect(!panel.isDictating)
    }

    @Test(arguments: [PanelState.Mode.press, .hold]) func whatIsOpenStaysWhenKeysAreNoLongerHeard(mode: PanelState.Mode) {
        var panel = PanelState(key: DictationKey(code: fn), mode: mode)
        panel.handle(.open)
        panel.handle(.keysIgnored)
        #expect(panel.appearance == .solid)
        guard mode == .press else { return }
        panel.tap(fn)
        panel.handle(.keysIgnored)
        #expect(panel.isDictating)
        #expect(panel.appearance == .solid)
    }

    @Test func combinationLeavesAPanelOpenedByHand() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.handle(.open)
        panel.down(fn)
        panel.down(leftArrow, .fn)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .solid)
    }

    @Test func missedReleaseIsPutRightByTheNextHold() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        panel.down(fn) // the release never reached us
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }
}

@Suite struct Ghost {
    /// Open, with the mouse somewhere else. Moving less than 30 is a nudge.
    private func openPanel() -> PanelState {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press, nudge: 30)
        panel.tap(fn)
        return panel
    }

    @Test func movingTheMouseMakesItAGhost() {
        var panel = openPanel()
        for _ in 0..<2 { panel.handle(.mouseMoved(distance: 10, closer: 0)) }
        #expect(panel.appearance == .solid)
        panel.handle(.mouseMoved(distance: 10, closer: -10))
        #expect(panel.appearance == .ghost)
    }

    @Test func nudgesDoNotAddUp() {
        var panel = openPanel()
        for _ in 0..<10 {
            panel.handle(.mouseMoved(distance: 20, closer: 0))
            panel.handle(.mouseRested)
        }
        #expect(panel.appearance == .solid)
    }

    @Test func headingForThePanelKeepsItSolid() {
        var panel = openPanel()
        for _ in 0..<40 { panel.handle(.mouseMoved(distance: 20, closer: 14)) } // 45 degrees
        #expect(panel.appearance == .solid)
        panel.handle(.mouseEntered)
        panel.handle(.mouseRested)
        #expect(panel.appearance == .solid)
    }

    @Test func stoppingShortOfThePanelMakesItAGhost() {
        var panel = openPanel()
        for _ in 0..<10 { panel.handle(.mouseMoved(distance: 20, closer: 20)) }
        panel.handle(.mouseRested)
        #expect(panel.appearance == .ghost)
    }

    @Test func turningAwayHalfwayMakesItAGhost() {
        var panel = openPanel()
        for _ in 0..<10 { panel.handle(.mouseMoved(distance: 20, closer: 20)) }
        for _ in 0..<10 { panel.handle(.mouseMoved(distance: 20, closer: -20)) }
        #expect(panel.appearance == .ghost)
    }

    @Test func clickingElsewhereMakesItAGhost() {
        var panel = openPanel()
        panel.handle(.clicked)
        #expect(panel.appearance == .ghost)
    }

    @Test func typingAndScrollingKeepItSolid() {
        var panel = openPanel()
        panel.tap(d)
        panel.handle(.otherInput)
        #expect(panel.appearance == .solid)
    }

    @Test func solidWhileTheMouseIsOverIt() {
        var panel = openPanel()
        panel.handle(.clicked)
        panel.handle(.mouseEntered)
        #expect(panel.appearance == .solid)
        panel.handle(.mouseMoved(distance: 200, closer: 0))
        panel.handle(.clicked)
        #expect(panel.appearance == .solid)
        panel.handle(.mouseLeft)
        #expect(panel.appearance == .ghost)
    }

    @Test func stayingOutsideIsNotLeaving() {
        var panel = openPanel()
        panel.handle(.mouseLeft)
        #expect(panel.appearance == .solid)
    }

    @Test func draggingSomethingElseAcrossItDoesNotWakeIt() {
        var panel = openPanel()
        panel.handle(.clicked)
        for _ in 0..<10 { panel.handle(.mouseDragged(distance: 50, closer: 50)) }
        #expect(panel.appearance == .ghost)
        panel.handle(.mouseEntered) // let go, and moved on over it
        #expect(panel.appearance == .solid)
    }

    @Test func draggingThePanelKeepsItSolid() {
        var panel = openPanel()
        panel.handle(.mouseEntered)
        panel.handle(.clicked)
        for _ in 0..<10 { panel.handle(.mouseDragged(distance: 50, closer: 0)) }
        #expect(panel.appearance == .solid)
        #expect(panel.isMouseOver)
    }

    /// The pointer may be just outside the edge you hold.
    @Test func resizingKeepsItSolid() {
        var panel = openPanel()
        panel.handle(.mouseLeft)
        panel.handle(.clicked)
        panel.handle(.resizeBegan)
        #expect(panel.appearance == .solid)
        panel.handle(.mouseDragged(distance: 500, closer: 0))
        #expect(panel.appearance == .solid)
        panel.handle(.resizeEnded)
        #expect(panel.appearance == .solid)
        panel.handle(.mouseMoved(distance: 500, closer: 0))
        #expect(panel.appearance == .ghost)
    }

    @Test func closedWhileResizingItOpensAsUsual() {
        var panel = openPanel()
        panel.handle(.resizeBegan)
        panel.tap(fn)
        #expect(panel.appearance == .hidden)
        panel.handle(.resizeEnded)
        #expect(panel.appearance == .hidden)
        panel.tap(fn)
        panel.handle(.clicked)
        #expect(panel.appearance == .ghost)
    }

    @Test func aDragThatBeganBeforeItOpenedMakesItAGhost() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press, nudge: 30)
        panel.handle(.mouseEntered) // where the panel will be
        panel.handle(.clicked)
        panel.tap(fn)
        panel.handle(.mouseEntered)
        panel.handle(.mouseDragged(distance: 20, closer: 0))
        #expect(panel.appearance == .solid)
        panel.handle(.mouseDragged(distance: 20, closer: 0))
        #expect(panel.appearance == .ghost)
    }

    @Test func alwaysOpensSolid() {
        var panel = openPanel()
        panel.handle(.clicked)
        panel.tap(fn)
        #expect(panel.appearance == .hidden)
        panel.tap(fn)
        #expect(panel.appearance == .solid)
        panel.handle(.mouseMoved(distance: 20, closer: 0))
        #expect(panel.appearance == .solid)
    }

    @Test func dictatingMakesAGhostOpenedByHandSolid() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.handle(.open)
        panel.handle(.clicked)
        panel.tap(fn)
        #expect(panel.appearance == .solid)
    }

    @Test func closedUnderTheMouseIsForgotten() {
        var panel = openPanel()
        panel.handle(.mouseEntered)
        panel.handle(.close)
        panel.tap(fn)
        panel.handle(.clicked)
        #expect(panel.appearance == .ghost)
    }

    @Test func theMouseNeverOpensIt() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        for event in [PanelState.Event.mouseMoved(distance: 500, closer: 0), .mouseRested, .clicked, .mouseEntered, .mouseLeft] {
            panel.handle(event)
            #expect(panel.appearance == .hidden)
        }
    }

    @Test func aClickWithTheKeyIsACombination() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.down(fn)
        panel.handle(.clicked)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    @Test func aGhostStillClosesWhenTheHeldKeyIsReleased() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        panel.handle(.clicked)
        #expect(panel.appearance == .ghost)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }
}

/// Starting the app shows for a moment that it is ready.
@Suite struct Greeting {
    private func greeting(_ mode: PanelState.Mode = .press) -> PanelState {
        var panel = PanelState(key: DictationKey(code: fn), mode: mode)
        panel.handle(.greet)
        return panel
    }

    @Test func showsForAMomentThenGoes() {
        var panel = greeting()
        #expect(panel.isGreeting)
        #expect(panel.appearance == .solid)
        panel.handle(.greeted)
        #expect(!panel.isGreeting)
        #expect(panel.appearance == .hidden)
    }

    /// For example because the folder is missing.
    @Test func whatNeedsYouStaysUntilYouCloseIt() {
        var panel = greeting()
        panel.handle(.needsYou)
        #expect(!panel.isGreeting)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
        panel.handle(.close)
        panel.handle(.needsYou)
        #expect(panel.appearance == .hidden)
    }

    @Test func neverTurnsIntoAGhost() {
        var panel = greeting()
        panel.handle(.clicked)
        panel.handle(.mouseMoved(distance: 500, closer: 0))
        #expect(panel.appearance == .solid)
    }

    @Test func pressingTheKeyShowsTheGlossaryAndItStays() {
        var panel = greeting()
        panel.tap(fn)
        #expect(!panel.isGreeting)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
        panel.tap(fn)
        #expect(panel.appearance == .hidden)
    }

    @Test func holdingTheKeyShowsTheGlossaryUntilYouLetGo() {
        var panel = greeting(.hold)
        panel.down(fn)
        panel.handle(.heldLongEnough)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    @Test func holdingTheKeyWhenTheMomentEndsDoesNotHideItInBetween() {
        var panel = greeting(.hold)
        panel.down(fn)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .solid)
        #expect(!panel.isGreeting)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    @Test func pressingTheKeyWhenTheMomentEndsDoesNotHideItInBetween() {
        var panel = greeting()
        panel.down(fn)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .solid)
        #expect(!panel.isGreeting)
    }

    @Test func aTapOrACombinationWhenTheMomentEndsStillLetsItGo() {
        var tapped = greeting(.hold)
        tapped.down(fn)
        tapped.handle(.greeted)
        tapped.handle(.keyUp(fn))
        #expect(tapped.appearance == .hidden)

        var combined = greeting()
        combined.down(fn)
        combined.handle(.greeted)
        combined.down(leftArrow, .fn)
        #expect(combined.appearance == .hidden)
    }

    @Test func greetedAgainItStaysForAWholeMoment() {
        var panel = greeting()
        panel.down(fn)
        panel.handle(.greeted)
        panel.handle(.greet)
        panel.down(leftArrow, .fn)
        #expect(panel.isGreeting)
        #expect(panel.appearance == .solid)
    }

    @Test func openingByHandReplacesIt() {
        var panel = greeting()
        panel.handle(.open)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
    }

    @Test func closedEarlyTheNextPressOpensAsUsual() {
        var panel = greeting()
        panel.handle(.close)
        panel.tap(fn)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
    }
}

@Suite struct Searching {
    private func searching(_ mode: PanelState.Mode = .press, key: UInt16 = fn, dictating: Bool = false) -> PanelState {
        var panel = PanelState(key: DictationKey(code: key), mode: mode, nudge: 40)
        if dictating { panel.tap(key) } else { panel.handle(.open) }
        panel.handle(.mouseEntered)
        panel.handle(.searchBegan)
        return panel
    }

    @Test func opensOnlyInAnOpenPanel() {
        #expect(searching().isSearching)
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.handle(.searchBegan)
        #expect(!panel.isSearching)
        panel.handle(.open)
        #expect(!panel.isSearching)
    }

    @Test func notWhileItSaysItIsReady() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .press)
        panel.handle(.greet)
        panel.handle(.searchBegan)
        #expect(!panel.isSearching)
    }

    @Test func staysSolidWhileYouType() {
        var panel = searching()
        panel.handle(.mouseLeft)
        panel.handle(.mouseMoved(distance: 500, closer: 0))
        panel.down(d)
        #expect(panel.appearance == .solid)
        #expect(panel.isSearching)
    }

    @Test func solidAfterPickingUntilTheMouseMoves() {
        var panel = searching()
        panel.handle(.mouseLeft)
        panel.handle(.mouseMoved(distance: 500, closer: 0))
        panel.handle(.searchEnded)
        #expect(!panel.isSearching)
        #expect(panel.appearance == .solid)
        panel.handle(.mouseMoved(distance: 50, closer: 0))
        #expect(panel.appearance == .ghost)
    }

    @Test func clickingElsewhereEndsItAndMakesAGhost() {
        var panel = searching()
        panel.handle(.clicked)
        #expect(panel.isSearching)
        panel.handle(.mouseLeft)
        panel.handle(.clicked)
        #expect(!panel.isSearching)
        #expect(panel.appearance == .ghost)
        // Closing the field makes macOS report that it lost the keyboard.
        panel.handle(.searchEnded)
        #expect(panel.appearance == .ghost)
    }

    @Test func closingThePanelEndsIt() {
        var panel = searching()
        panel.handle(.close)
        #expect(!panel.isSearching)
        panel.handle(.open)
        #expect(!panel.isSearching)
    }

    @Test(arguments: [fn, rightOption]) func pressToStartEndsItAndKeepsThePanel(key: UInt16) {
        var panel = searching(key: key)
        panel.tap(key)
        #expect(!panel.isSearching)
        #expect(panel.isDictating)
        #expect(panel.appearance == .solid)
    }

    @Test func pressToStopEndsItAndHidesThePanel() {
        var panel = searching(dictating: true)
        #expect(panel.isSearching)
        panel.tap(fn)
        #expect(!panel.isSearching)
        #expect(panel.appearance == .hidden)
    }

    @Test func aNormalKeyEndsItAsItGoesDown() {
        for mode in [PanelState.Mode.press, .hold] {
            var panel = searching(mode, key: f5)
            panel.down(f5)
            #expect(!panel.isSearching)
        }
    }

    @Test func holdingEndsItBeforeYouLetGo() {
        var panel = searching(.hold)
        panel.down(fn)
        #expect(panel.isWaitingForHold)
        panel.handle(.heldLongEnough)
        #expect(!panel.isSearching)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    /// Fn+Delete and Command+A must keep working on what you typed, instead of landing in the app behind it.
    @Test(arguments: [PanelState.Mode.press, .hold]) func aCombinationDoesNotEndIt(mode: PanelState.Mode) {
        var panel = searching(mode)
        panel.down(fn)
        panel.down(leftArrow, .fn)
        panel.handle(.heldLongEnough)
        panel.handle(.keyUp(leftArrow))
        panel.handle(.keyUp(fn))
        #expect(panel.isSearching)
    }
}
