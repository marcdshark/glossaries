import Testing
@testable import GlossariesCore

private let fn: UInt16 = 63
private let rightOption: UInt16 = 61
private let leftCommand: UInt16 = 55
private let escape: UInt16 = 53
private let space: UInt16 = 49
private let right: UInt16 = 124
private let f5: UInt16 = 96
private let k: UInt16 = 40
private let microphone: UInt16 = 176

@Suite struct RecordingAKey {
    /// Presses these after each other and lets go of them in the other order. Gives the first answer.
    private func press(
        _ keys: [(UInt16, Modifiers)], in recorder: inout KeyRecorder
    ) -> KeyRecorder.Answer? {
        var answers = keys.map { recorder.handle(.keyDown($0.0, $0.1, isRepeat: false)) }
        answers += keys.reversed().map { recorder.handle(.keyUp($0.0)) }
        return answers.compactMap { $0 }.first
    }

    @Test(arguments: [fn, rightOption, leftCommand]) func aModifierByItselfCanBeTheDictationKey(code: UInt16) {
        var recorder = KeyRecorder(for: .dictation)
        #expect(press([(code, [])], in: &recorder) == .recorded(Keystroke(code: code)))
    }

    @Test func aModifierCountsOnlyWhenYouLetGo() {
        var recorder = KeyRecorder(for: .dictation)
        #expect(recorder.handle(.keyDown(fn, [], isRepeat: false)) == nil)
        #expect(recorder.handle(.keyUp(fn)) == .recorded(Keystroke(code: fn)))
    }

    @Test func aShortcutNeedsMoreThanAModifier() {
        var recorder = KeyRecorder(for: .shortcut(.search))
        #expect(press([(rightOption, [])], in: &recorder) == nil)
        #expect(press([(rightOption, []), (leftCommand, .option), (k, [.option, .command])], in: &recorder)
            == .recorded(Keystroke(code: k, modifiers: [.option, .command])))
    }

    @Test func twoModifiersTogetherAreNoKey() {
        var recorder = KeyRecorder(for: .dictation)
        #expect(press([(rightOption, []), (leftCommand, .option)], in: &recorder) == nil)
        #expect(press([(fn, [])], in: &recorder) == .recorded(Keystroke(code: fn)))
    }

    /// So the rest of the press does nothing in the panel, or in the window you are in.
    @Test func aCombinationCountsWhenYouLetGoOfAnyOfIt() {
        for first in [k, leftCommand] {
            var recorder = KeyRecorder(for: .dictation)
            _ = recorder.handle(.keyDown(leftCommand, [], isRepeat: false))
            #expect(recorder.handle(.keyDown(k, .command, isRepeat: false)) == nil)
            #expect(recorder.found == Keystroke(code: k, modifiers: .command))
            #expect(recorder.handle(.keyDown(k, .command, isRepeat: true)) == nil)
            #expect(recorder.handle(.keyUp(first)) == .recorded(Keystroke(code: k, modifiers: .command)))
            #expect(recorder.found == nil)
        }
    }

    @Test func theSamePressSeenTwiceIsOnePress() {
        var recorder = KeyRecorder(for: .shortcut(.toggle))
        for _ in 0..<2 { _ = recorder.handle(.keyDown(k, [.control, .option], isRepeat: false)) }
        #expect(recorder.handle(.keyUp(k)) == .recorded(Keystroke(code: k, modifiers: [.control, .option])))
    }

    @Test func escCancels() {
        var recorder = KeyRecorder(for: .dictation)
        #expect(recorder.handle(.keyDown(escape, [], isRepeat: false)) == .cancelled)
        #expect(press([(leftCommand, []), (escape, .command)], in: &recorder) == .recorded(Keystroke(code: escape, modifiers: .command)))
    }

    /// The one that opened the recording, such as Return on the button.
    @Test func aKeyThatIsStillDownDoesNotCount() {
        var recorder = KeyRecorder(for: .dictation)
        #expect(recorder.handle(.keyDown(f5, [], isRepeat: true)) == nil)
        #expect(recorder.handle(.keyUp(f5)) == nil)
    }

    @Test func fnItselfAlsoSendsAGlobeKey() {
        var recorder = KeyRecorder(for: .dictation)
        #expect(press([(fn, []), (179, .fn)], in: &recorder) == .recorded(Keystroke(code: fn)))
    }

    /// Command and Tab to look something up in another app is not choosing a dictation key.
    @Test func losingTheKeyboardOnlyCountsForAShortcut() {
        for (use, expected) in [(KeyUse.dictation, nil), (.shortcut(.search), Keystroke(code: 48, modifiers: .command))] {
            var recorder = KeyRecorder(for: use)
            #expect(recorder.foundOnLosingKeyboard == nil)
            _ = recorder.handle(.keyDown(48, .command, isRepeat: false))
            #expect(recorder.foundOnLosingKeyboard == expected)
        }
    }

    /// macOS marks these as if Fn were held.
    @Test func arrowsAndFunctionKeysLeaveOutFn() {
        var recorder = KeyRecorder(for: .shortcut(.next))
        #expect(press([(right, [.fn, .control, .option])], in: &recorder) == .recorded(Keystroke(code: right, modifiers: [.control, .option])))
        #expect(press([(f5, .fn)], in: &recorder) == .recorded(Keystroke(code: f5)))
        #expect(press([(microphone, .fn)], in: &recorder) == .recorded(Keystroke(code: microphone)))
        #expect(press([(k, [.fn, .control])], in: &recorder) == .recorded(Keystroke(code: k, modifiers: [.fn, .control])))
    }
}

@Suite struct RefusingAKey {
    private let rules = KeyRules(
        dictation: Keystroke(code: f5), shortcuts: [.search: Keystroke(code: k, modifiers: [.control, .option])],
        mac: [
            Keystroke(code: right, modifiers: .control), Keystroke(code: 103), Keystroke(code: microphone),
            Keystroke(code: space, modifiers: .control), Keystroke(code: space, modifiers: .command), Keystroke(code: k, modifiers: [.fn, .control]),
        ])

    /// Also when macOS has something for it, such as the microphone key.
    @Test(arguments: [
        Keystroke(code: fn), Keystroke(code: 96), Keystroke(code: microphone), Keystroke(code: space, modifiers: .option),
        Keystroke(code: space, modifiers: .control), Keystroke(code: k, modifiers: .command),
    ])
    func theDictationKeyIsTheOneOfYourDictationApp(key: Keystroke) {
        #expect(rules.trouble(with: key, for: .dictation) == nil)
    }

    @Test func aKeyYouTypeWithIsNoDictationKey() {
        #expect(rules.trouble(with: Keystroke(code: k), for: .dictation) == .typing)
        #expect(rules.trouble(with: Keystroke(code: k, modifiers: .shift), for: .dictation) == .typing)
        #expect(rules.trouble(with: Keystroke(code: right), for: .dictation) == .typing)
    }

    /// Pressed to go somewhere else, not to choose it.
    @Test func theDictationKeyIsNotHowYouLeave() {
        #expect(rules.trouble(with: Keystroke(code: space, modifiers: .command), for: .dictation) == .mac)
        #expect(rules.trouble(with: Keystroke(code: right, modifiers: .control), for: .dictation) == .mac)
    }

    /// A dictation app pastes what you said, and that may arrive while you choose.
    @Test func whatYouEditWithIsNoDictationKey() {
        let v: UInt16 = 9, rules = KeyRules(dictation: Keystroke(code: fn), shortcuts: [:], mac: [], editing: [v])
        #expect(rules.trouble(with: Keystroke(code: v, modifiers: .command), for: .dictation) == .editing)
        #expect(rules.trouble(with: Keystroke(code: v, modifiers: [.command, .shift]), for: .dictation) == .editing)
        #expect(rules.trouble(with: Keystroke(code: v, modifiers: [.command, .control]), for: .dictation) == nil)
        #expect(rules.trouble(with: Keystroke(code: k, modifiers: .command), for: .dictation) == nil)
    }

    @Test(arguments: [[(UInt16(55), true), (9, true), (9, false), (55, false)], [(55, true), (9, true), (55, false), (9, false)], [(9, true), (9, false)]])
    func aPasteIsNeverTheCommandKeyByItself(events: [(UInt16, Bool)]) {
        var recorder = KeyRecorder(for: .dictation)
        let answers = events.compactMap { code, isDown in
            recorder.handle(isDown ? .keyDown(code, code == 9 ? .command : [], isRepeat: false) : .keyUp(code))
        }
        #expect(answers == [.recorded(Keystroke(code: 9, modifiers: .command))])
    }

    @Test func twoThingsCannotHaveTheSameKey() {
        #expect(rules.trouble(with: Keystroke(code: k, modifiers: [.control, .option]), for: .dictation) == .shortcut(.search))
        #expect(rules.trouble(with: Keystroke(code: k, modifiers: [.control, .option]), for: .shortcut(.next)) == .shortcut(.search))
        #expect(rules.trouble(with: Keystroke(code: f5), for: .shortcut(.next)) == .dictation)
        // Choosing the same one again is fine.
        #expect(rules.trouble(with: Keystroke(code: k, modifiers: [.control, .option]), for: .shortcut(.search)) == nil)
    }

    /// Holding the dictation key and another one would do both.
    @Test func aShortcutMayUseTheModifierThatIsTheDictationKey() {
        let rules = KeyRules(dictation: Keystroke(code: rightOption), shortcuts: [:], mac: [])
        #expect(rules.trouble(with: Keystroke(code: k, modifiers: [.control, .option]), for: .shortcut(.next)) == nil)
    }

    @Test func whatMacOSUsesIsRefused() {
        #expect(rules.trouble(with: Keystroke(code: right, modifiers: .control), for: .shortcut(.next)) == .mac)
        #expect(rules.trouble(with: Keystroke(code: 103), for: .shortcut(.next)) == .mac)
        // With Fn it is another one.
        let withFn = KeyRules(dictation: Keystroke(code: fn), shortcuts: [:], mac: [Keystroke(code: k, modifiers: [.fn, .control, .option])])
        #expect(withFn.trouble(with: Keystroke(code: k, modifiers: [.control, .option]), for: .shortcut(.next)) == nil)
    }

    @Test func aShortcutNeverTakesAKeyYouTypeWith() {
        for modifiers: Modifiers in [[], .shift, .fn] {
            #expect(rules.trouble(with: Keystroke(code: k, modifiers: modifiers), for: .shortcut(.next)) == .typing)
        }
        // Copy and paste, a symbol, a word to the right, stopping something in a terminal.
        for modifiers: Modifiers in [.command, [.command, .shift], .option, [.option, .shift], .control, [.control, .shift], [.control, .fn]] {
            #expect(rules.trouble(with: Keystroke(code: 2, modifiers: modifiers), for: .shortcut(.next)) == .apps)
            #expect(rules.trouble(with: Keystroke(code: 126, modifiers: modifiers), for: .shortcut(.next)) == .apps)
        }
        for modifiers: Modifiers in [[.option, .command], [.control, .option], [.control, .option, .command, .shift]] {
            #expect(rules.trouble(with: Keystroke(code: 2, modifiers: modifiers), for: .shortcut(.next)) == nil)
        }
        #expect(rules.trouble(with: Keystroke(code: 97), for: .shortcut(.next)) == nil)
        #expect(rules.trouble(with: Keystroke(code: 97, modifiers: .option), for: .shortcut(.next)) == nil)
    }
}
