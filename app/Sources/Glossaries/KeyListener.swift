import AppKit
import GlossariesCore

/// Watches keys, clicks, scrolling and, while the panel is open, the mouse. Listen-only: it cannot block or change them.
@MainActor
final class KeyListener {
    static var isAllowed: Bool { CGPreflightListenEventAccess() }
    /// Tries it, because macOS may say no while it does let the app listen. Only do this after you asked for the permission; macOS may show its own prompt otherwise.
    /// Only for keys, because macOS may let the app hear the mouse without them.
    static var hearsKeys: Bool {
        let trial = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: 1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue,
            callback: { _, _, event, _ in Unmanaged.passUnretained(event) }, userInfo: nil)
        guard let trial else { return false }
        defer { CFMachPortInvalidate(trial) }
        return CGEvent.tapIsEnabled(tap: trial)
    }

    private let onEvent: (PanelState.Event) -> Void
    /// macOS paused listening to the keys for a moment, so a key release may have been missed.
    private let onGap: () -> Void
    /// Where the mouse is on the screen, and whether a button is down.
    private let onMouse: (CGPoint, _ isDragging: Bool) -> Void
    private var tap: CFMachPort?
    private var mouseTap: CFMachPort?

    /// Off while the panel is hidden, so moving the mouse then costs nothing.
    var followsMouse = false {
        didSet {
            if let mouseTap, followsMouse != oldValue { CGEvent.tapEnable(tap: mouseTap, enable: followsMouse) }
        }
    }

    /// Nil when macOS refuses. Only create this once `isAllowed` or `hearsKeys`; macOS may show its own prompt otherwise.
    init?(
        onEvent: @escaping (PanelState.Event) -> Void, onGap: @escaping () -> Void,
        onMouse: @escaping (CGPoint, _ isDragging: Bool) -> Void
    ) {
        self.onEvent = onEvent
        self.onGap = onGap
        self.onMouse = onMouse
        tap = listen(to: [
            .flagsChanged, .keyDown, .keyUp, Self.systemDefined,
            .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel,
        ])
        guard tap != nil else { return nil }
        mouseTap = listen(to: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged])
        if let mouseTap { CGEvent.tapEnable(tap: mouseTap, enable: false) }
    }

    /// False once macOS no longer lets it listen.
    var isListening: Bool {
        restartStoppedTaps()
        return tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false
    }

    /// Call this before letting go of it, because macOS would keep calling it.
    func stop() {
        for tap in [tap, mouseTap].compactMap({ $0 }) { CFMachPortInvalidate(tap) }
        tap = nil
        mouseTap = nil
    }

    private func listen(to types: [CGEventType]) -> CFMachPort? {
        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: types.reduce(0) { $0 | 1 << $1.rawValue },
            callback: { _, type, event, listener in
                // The tap sits on the main run loop, so this is always the main thread.
                MainActor.assumeIsolated {
                    Unmanaged<KeyListener>.fromOpaque(listener!).takeUnretainedValue().receive(type, event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        if let tap { CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes) }
        return tap
    }

    /// macOS reports every tap that stops, also when we switched it off ourselves. So this only switches on what should be on.
    private func restartStoppedTaps() {
        if followsMouse, let mouseTap, !CGEvent.tapIsEnabled(tap: mouseTap) { CGEvent.tapEnable(tap: mouseTap, enable: true) }
        if let tap, !CGEvent.tapIsEnabled(tap: tap) {
            CGEvent.tapEnable(tap: tap, enable: true)
            onGap()
        }
    }

    /// Nil when it is about something else than a key.
    static func keyEvent(_ type: CGEventType, _ event: CGEvent) -> PanelState.Event? {
        let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let held = Modifiers(event.flags)
        switch type {
        case .keyDown: return .keyDown(code, held, isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
        case .keyUp: return .keyUp(code)
        case .flagsChanged:
            if let bit = flagBits[code], event.flags.rawValue & bit == 0 { return .keyUp(code) }
            return .keyDown(code, held.subtracting(DictationKey.modifierKeys[code] ?? []), isRepeat: false)
        default: return nil
        }
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        if let key = Self.keyEvent(type, event) { return onEvent(key) }
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            restartStoppedTaps()
        case .scrollWheel:
            if Self.isScrolledByHand(event) { onEvent(.otherInput) }
        case Self.systemDefined:
            if Self.isMediaKeyDown(event) { onEvent(.otherInput) }
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            onMouse(event.unflippedLocation, false)
            onEvent(.clicked)
        default:
            onMouse(event.unflippedLocation, type != .mouseMoved)
        }
    }

    static func isDown(_ code: UInt16) -> Bool {
        // keyState is always false for most modifiers, so read their own bit.
        guard let bit = flagBits[code] else { return CGEventSource.keyState(.combinedSessionState, key: code) }
        return CGEventSource.flagsState(.combinedSessionState).rawValue & bit != 0
    }

    /// Not the momentum after the fingers left, and not fingers only resting on the trackpad.
    private static func isScrolledByHand(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0
            && (event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) != 0
                || event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) != 0)
    }

    /// Volume, brightness and playback keys (NX_SUBTYPE_AUX_CONTROL_BUTTONS); 0xA in the second byte means down.
    private static func isMediaKeyDown(_ event: CGEvent) -> Bool {
        guard let event = NSEvent(cgEvent: event), event.subtype.rawValue == 8 else { return false }
        return (event.data1 >> 8) & 0xFF == 0xA
    }

    /// NX_SYSDEFINED, which CGEventType has no name for.
    private static let systemDefined = CGEventType(rawValue: 14)!

    /// The bit that says this exact modifier is down (NX_DEVICE… in IOLLEvent.h); left and right differ.
    private static let flagBits: [UInt16: UInt64] = [
        63: CGEventFlags.maskSecondaryFn.rawValue,
        59: 0x1, 62: 0x2000,
        58: 0x20, 61: 0x40,
        56: 0x2, 60: 0x4,
        55: 0x8, 54: 0x10,
    ]
}

extension Modifiers {
    fileprivate init(_ flags: CGEventFlags) {
        self = []
        if flags.contains(.maskSecondaryFn) { insert(.fn) }
        if flags.contains(.maskControl) { insert(.control) }
        if flags.contains(.maskAlternate) { insert(.option) }
        if flags.contains(.maskShift) { insert(.shift) }
        if flags.contains(.maskCommand) { insert(.command) }
    }
}
