import CoreGraphics
import GlossariesCore

/// Watches keys and clicks in every app. Listen-only: it cannot block or change them.
@MainActor
final class KeyListener {
    static var isAllowed: Bool { CGPreflightListenEventAccess() }

    private let onEvent: (PanelState.Event) -> Void
    private var tap: CFMachPort?

    /// Nil when macOS refuses. Only create this once `isAllowed`; macOS may show its own prompt otherwise.
    init?(onEvent: @escaping (PanelState.Event) -> Void) {
        self.onEvent = onEvent
        let types: [CGEventType] = [.flagsChanged, .keyDown, .keyUp, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        tap = CGEvent.tapCreate(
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
        guard let tap else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let held = Modifiers(event.flags)
        switch type {
        case .keyDown:
            onEvent(.keyDown(code, held, isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0))
        case .keyUp:
            onEvent(.keyUp(code))
        case .flagsChanged:
            if let bit = Self.flagBits[code], event.flags.rawValue & bit == 0 {
                onEvent(.keyUp(code))
            } else {
                onEvent(.keyDown(code, held.subtracting(DictationKey.modifierKeys[code] ?? []), isRepeat: false))
            }
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        default:
            onEvent(.mouseDown)
        }
    }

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
