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
