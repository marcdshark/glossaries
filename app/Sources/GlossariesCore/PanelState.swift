/// Modifier keys held down, without telling left from right.
public struct Modifiers: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let fn = Modifiers(rawValue: 1)
    public static let control = Modifiers(rawValue: 2)
    public static let option = Modifiers(rawValue: 4)
    public static let shift = Modifiers(rawValue: 8)
    public static let command = Modifiers(rawValue: 16)
}

/// Fn, a single modifier (left and right have their own code), a normal key, or a normal key with modifiers.
public struct DictationKey: Equatable, Sendable {
    public var code: UInt16
    public var modifiers: Modifiers

    public init(code: UInt16, modifiers: Modifiers = []) {
        self.code = code
        self.modifiers = modifiers
    }

    /// The modifier each modifier key code stands for.
    public static let modifierKeys: [UInt16: Modifiers] = [
        63: .fn,
        59: .control, 62: .control,
        58: .option, 61: .option,
        56: .shift, 60: .shift,
        55: .command, 54: .command,
    ]

    var isModifier: Bool { Self.modifierKeys[code] != nil }

    /// macOS marks arrows and function keys as if Fn were held, so an extra Fn is ignored.
    func matches(_ held: Modifiers) -> Bool {
        held == modifiers || held.subtracting(.fn) == modifiers
    }
}

/// Decides whether the panel shows. Knows nothing about windows, timers or events from macOS.
public struct PanelState {
    public enum Mode: String, Sendable { case press, hold }

    public enum Event {
        /// The modifiers are the other ones held, not the key itself.
        case keyDown(UInt16, Modifiers, isRepeat: Bool)
        case keyUp(UInt16)
        /// A click, a scroll or a media key such as volume.
        case otherInput
        /// The caller sends this a moment after `isWaitingForHold` turns true.
        case heldLongEnough
        /// Opened by hand, not by dictating.
        case open
        case close
    }

    public enum Appearance { case hidden, solid }

    public let key: DictationKey
    public let mode: Mode

    private var isOpen = false
    private var isDictating = false
    /// A modifier is down and nothing else was used with it so far, so it may still be a combination.
    private var isAlone = false

    public init(key: DictationKey, mode: Mode) {
        self.key = key
        self.mode = mode
    }

    public var appearance: Appearance { isOpen ? .solid : .hidden }
    public var isWaitingForHold: Bool { mode == .hold && isAlone }

    public mutating func handle(_ event: Event) {
        switch event {
        case .keyDown(key.code, _, isRepeat: true):
            break
        case .keyDown(key.code, let held, _):
            if key.isModifier {
                isAlone = held.isEmpty
            } else if key.matches(held) {
                setDictating(mode == .hold || !isDictating)
            }
        case .keyDown(let code, _, _):
            // Fn also sends a Globe key of its own.
            if !(key.code == 63 && code == 179) { isAlone = false }
        case .otherInput:
            isAlone = false
        case .keyUp(key.code):
            if mode == .hold {
                if isDictating { setDictating(false) }
            } else if isAlone {
                setDictating(!isDictating)
            }
            isAlone = false
        case .keyUp:
            break
        case .heldLongEnough:
            if isWaitingForHold { setDictating(true) }
            isAlone = false
        case .open:
            isOpen = true
        case .close:
            isOpen = false
            isDictating = false
        }
    }

    private mutating func setDictating(_ dictating: Bool) {
        isDictating = dictating
        isOpen = dictating
    }
}
