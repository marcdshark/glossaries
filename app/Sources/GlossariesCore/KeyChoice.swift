/// What a shortcut can do. There are none until you choose them.
public enum Shortcut: String, CaseIterable, Sendable {
    case toggle, search, previous, next
}

/// A key you choose by pressing it: your dictation key, or a shortcut.
public typealias Keystroke = DictationKey

public enum KeyUse: Hashable, Sendable {
    case dictation
    case shortcut(Shortcut)
}

extension DictationKey {
    /// F1 to F20, in that order.
    public static let functionKeys: [UInt16] = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
    ]
    /// The one with a microphone on it, where F5 is.
    private static let microphone: UInt16 = 176
    private static let arrows: Set<UInt16> = [123, 124, 125, 126]
    /// These, Home, End, Page Up and Down, Forward Delete and Help. macOS marks them as if Fn were held.
    private static let marked = arrows.union(functionKeys).union([microphone, 115, 119, 116, 121, 117, 114])

    /// As macOS tells it, without an Fn that says nothing.
    public init(pressed code: UInt16, with held: Modifiers) {
        self.init(code: code, modifiers: Self.marked.contains(code) ? held.subtracting(.fn) : held)
    }

    var isFunctionKey: Bool { Self.functionKeys.contains(code) || code == Self.microphone }
    var isArrow: Bool { Self.arrows.contains(code) }
}

/// Finds out which key you press. It counts when you let go, so nothing of that press is left for anything else.
public struct KeyRecorder {
    public enum Answer: Equatable, Sendable {
        case recorded(Keystroke)
        case cancelled
    }

    private let use: KeyUse
    /// What you hold now, once it is more than modifiers.
    public private(set) var found: Keystroke?
    /// What to do with it when something else gets the keyboard. For a shortcut the app can then say why not. But a dictation key
    /// may be almost anything, and you probably only went to look something up.
    public var foundOnLosingKeyboard: Keystroke? { use == .dictation ? nil : found }
    /// The modifier you hold, as long as there is nothing else with it.
    private var alone: UInt16?

    public init(for use: KeyUse) { self.use = use }

    public mutating func handle(_ event: PanelState.Event) -> Answer? {
        switch event {
        // Fn also sends a Globe key of its own, and Caps Lock never tells when you let go.
        case .keyDown(179, _, _), .keyDown(57, _, _), .keyDown(_, _, isRepeat: true): break
        case .keyDown(53, [], _): return .cancelled
        case .keyDown(let code, let held, _):
            if DictationKey.modifierKeys[code] == nil {
                (found, alone) = (Keystroke(pressed: code, with: held), nil)
            } else if found == nil {
                alone = held.isEmpty ? code : nil
            }
        case .keyUp(let code):
            let isModifier = DictationKey.modifierKeys[code] != nil
            let key = found.flatMap { $0.code == code || isModifier ? $0 : nil }
                ?? (alone == code && use == .dictation ? Keystroke(code: code) : nil)
            if isModifier || key != nil { (found, alone) = (nil, nil) }
            return key.map(Answer.recorded)
        default: break
        }
        return nil
    }
}

/// Why you cannot have that key.
public enum KeyTrouble: Equatable, Sendable {
    /// You need it to type.
    case typing
    /// The apps you work in use it, such as copy, or a word to the left.
    case apps
    /// Copy, paste and the like. As a dictation key it would open the panel all day.
    case editing
    case mac
    case dictation
    case shortcut(Shortcut)
    /// Another app has it. macOS only tells when that app asked for it to be the only one.
    case otherApp
    /// The app cannot tell you which key it is.
    case nameless
}

public struct KeyRules {
    private let dictation: Keystroke
    private let shortcuts: [Shortcut: Keystroke]
    private let mac: [Keystroke]
    private let editing: [UInt16]

    /// - Parameter mac: the shortcuts of macOS itself that are switched on.
    /// - Parameter editing: the keys that copy, paste and so on together with Command.
    public init(dictation: Keystroke, shortcuts: [Shortcut: Keystroke], mac: [Keystroke], editing: [UInt16] = []) {
        (self.dictation, self.shortcuts, self.mac, self.editing) = (dictation, shortcuts, mac, editing)
    }

    public func trouble(with key: Keystroke, for use: KeyUse) -> KeyTrouble? {
        if let other = shortcuts.first(where: { $0.value == key && .shortcut($0.key) != use }) { return .shortcut(other.key) }
        let extra = key.modifiers.subtracting(.shift)
        if use == .dictation {
            // It takes you somewhere else, such as Spotlight or another space.
            if mac.contains(key), extra.contains(.command) || key.isArrow { return .mac }
            // Maybe you did not even press it: many dictation apps paste what you said.
            if extra == .command, editing.contains(key.code) { return .editing }
            // The app only listens to it, so it may be one that something else uses. That is your dictation app.
            return !key.isModifier && !key.isFunctionKey && extra.isEmpty ? .typing : nil
        }
        if key == dictation { return .dictation }
        if mac.contains(key) { return .mac }
        if key.isFunctionKey { return nil }
        // With one of these you copy, type a symbol, or stop something in a terminal.
        switch extra.subtracting(.fn).rawValue.nonzeroBitCount {
        case 0: return .typing
        case 1: return .apps
        default: return nil
        }
    }
}
