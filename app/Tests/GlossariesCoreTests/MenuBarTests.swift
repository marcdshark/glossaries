import Testing
@testable import GlossariesCore

private let fn: UInt16 = 63

/// A click on the menu bar icon, or the shortcut for it.
@Suite struct MenuBar {
    private var panel = PanelState(key: DictationKey(code: fn), mode: .press, nudge: 40)

    @Test mutating func opensAndCloses() {
        panel.handle(.toggle)
        #expect(panel.appearance == .solid)
        panel.handle(.toggle)
        #expect(panel.appearance == .hidden)
    }

    /// On the way to the icon it always turns into a ghost, and so does the click itself.
    @Test mutating func alsoClosesAGhost() {
        panel.handle(.toggle)
        panel.handle(.mouseMoved(distance: 400, closer: 0))
        panel.handle(.clicked)
        #expect(panel.appearance == .ghost)
        panel.handle(.toggle)
        #expect(panel.appearance == .hidden)
    }

    @Test mutating func staysUntilYouCloseIt() {
        panel.handle(.toggle)
        panel.handle(.mouseMoved(distance: 400, closer: 0))
        panel.handle(.mouseRested)
        #expect(panel.appearance == .ghost)
        panel.handle(.close)
        #expect(panel.appearance == .hidden)
    }

    @Test mutating func hidesWhenYouStopDictating() {
        panel.handle(.toggle)
        for expected in [PanelState.Appearance.solid, .hidden] {
            panel.handle(.keyDown(fn, [], isRepeat: false))
            panel.handle(.keyUp(fn))
            #expect(panel.appearance == expected)
        }
    }

    @Test func hidesWhenYouLetGoOfTheKey() {
        var panel = PanelState(key: DictationKey(code: fn), mode: .hold)
        panel.handle(.toggle)
        panel.handle(.keyDown(fn, [], isRepeat: false))
        panel.handle(.heldLongEnough)
        #expect(panel.appearance == .solid)
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .hidden)
    }

    /// Closed while you dictate, the next press opens it again.
    @Test mutating func whileDictatingItIsLikeClosing() {
        panel.handle(.keyDown(fn, [], isRepeat: false))
        panel.handle(.keyUp(fn))
        panel.handle(.toggle)
        #expect(panel.appearance == .hidden)
        #expect(!panel.isDictating)
        panel.handle(.keyDown(fn, [], isRepeat: false))
        panel.handle(.keyUp(fn))
        #expect(panel.appearance == .solid)
    }

    /// You want your notes, not the message that they are ready.
    @Test mutating func whileItSaysItIsReadyYouGetYourNotes() {
        panel.handle(.greet)
        panel.handle(.toggle)
        #expect(panel.appearance == .solid)
        #expect(!panel.isGreeting)
        panel.handle(.greeted)
        #expect(panel.appearance == .solid)
    }
}
