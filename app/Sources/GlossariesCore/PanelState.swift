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
        /// The caller hears no keys for a while, so not when you let go either.
        case keysIgnored
        /// A scroll or a media key such as volume.
        case otherInput
        case clicked
        /// How far the mouse went, and how much of that brought it closer to the panel.
        case mouseMoved(distance: Double, closer: Double)
        /// The same, with a button down.
        case mouseDragged(distance: Double, closer: Double)
        /// The caller sends this once the mouse has been still for a moment.
        case mouseRested
        case mouseEntered
        case mouseLeft
        /// You hold an edge of the panel. The mouse may be just outside it.
        case resizeBegan
        case resizeEnded
        case searchBegan
        /// You picked something, closed search, or it lost the keyboard.
        case searchEnded
        /// The caller sends this a moment after `isWaitingForHold` turns true.
        case heldLongEnough
        /// Opened by hand, not by dictating.
        case open
        case close
        /// A click on the menu bar icon, or your shortcut for it.
        case toggle
        /// The app has started: say for a moment that it is ready.
        case greet
        /// The caller sends this when that moment is over.
        case greeted
        /// Or this, when there is something you have to do first. Then it stays.
        case needsYou
    }

    public enum Appearance { case hidden, ghost, solid }

    public let key: DictationKey
    public let mode: Mode
    /// How far the mouse may move before it counts as moving.
    public let nudge: Double

    private var isOpen = false
    private var isGhost = false
    public private(set) var isGreeting = false
    private var isGreetingOver = false
    public private(set) var isMouseOver = false
    /// The last click began on the panel, so a drag moves the panel itself.
    private var isHeld = false
    public private(set) var isResizing = false
    /// The search field is open and has the keyboard. It ends as soon as a press counts as dictating.
    public private(set) var isSearching = false
    /// What the mouse did since it last rested.
    private var moved = (distance: 0.0, closer: 0.0)
    public private(set) var isDictating = false
    /// A modifier is down and nothing else was used with it so far, so it may still be a combination.
    private var isAlone = false

    public init(key: DictationKey, mode: Mode, nudge: Double = 0) {
        self.key = key
        self.mode = mode
        self.nudge = nudge
    }

    public var appearance: Appearance { !isOpen ? .hidden : isGhost && !staysSolid ? .ghost : .solid }
    private var staysSolid: Bool { isMouseOver || isResizing || isGreeting || isSearching }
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
        case .keysIgnored:
            isAlone = false
            if mode == .hold, isDictating { setDictating(false) }
        case .otherInput:
            isAlone = false
        case .clicked:
            isAlone = false
            isHeld = isOpen && isMouseOver
            if !isMouseOver { (isGhost, isSearching) = (true, false) }
        case .mouseMoved(let distance, let closer):
            move(distance, closer)
        case .mouseDragged(let distance, let closer):
            if isHeld { break }
            // Dragging something else across the panel does not wake it.
            isMouseOver = false
            move(distance, closer)
        case .mouseRested:
            countMovement()
            moved = (0, 0)
        case .mouseEntered:
            isMouseOver = true
        case .mouseLeft:
            if isMouseOver { isGhost = true }
            isMouseOver = false
        case .resizeBegan:
            isResizing = isOpen
        case .resizeEnded:
            isResizing = false
            isGhost = false
            moved = (0, 0)
        case .searchBegan:
            isSearching = isOpen && !isGreeting
        case .searchEnded:
            // Not when a click elsewhere already ended it, because that makes a ghost.
            guard isSearching else { break }
            isSearching = false
            isGhost = false
            moved = (0, 0)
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
            setOpen(true)
        case .close:
            setOpen(false)
            isDictating = false
        case .toggle:
            handle(isOpen && !isGreeting ? .close : .open)
        case .greet:
            setOpen(true)
            isGreeting = true
        case .greeted:
            isGreetingOver = isGreeting
        case .needsYou:
            if isGreeting { setOpen(true) }
        }
        // A key that is down may be about to open the panel, so wait instead of hiding it in between.
        if isGreetingOver, !isAlone { setOpen(false) }
    }

    private mutating func setDictating(_ dictating: Bool) {
        isDictating = dictating
        setOpen(dictating)
    }

    /// Every time it opens it starts solid.
    private mutating func setOpen(_ open: Bool) {
        if !isOpen { isMouseOver = false }
        isOpen = open
        isGhost = false
        isResizing = isResizing && open
        isSearching = false
        isGreeting = false
        isGreetingOver = false
        moved = (0, 0)
    }

    private mutating func move(_ distance: Double, _ closer: Double) {
        moved.distance += distance
        moved.closer += closer
        // Heading for the panel: you want to use it, so it stays solid.
        if moved.closer < moved.distance / 2 { countMovement() }
    }

    private mutating func countMovement() {
        if !isMouseOver, moved.distance >= nudge { isGhost = true }
    }
}
