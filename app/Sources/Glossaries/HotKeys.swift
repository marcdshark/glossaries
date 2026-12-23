import Carbon.HIToolbox
import GlossariesCore

/// Hears your shortcuts in every app, with macOS's own way for that. It needs no permission, and takes no key you did not choose.
@MainActor
final class HotKeys {
    private let onPress: (Shortcut) -> Void
    private var taken: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?

    init(onPress: @escaping (Shortcut) -> Void) { self.onPress = onPress }

    /// These, and no longer the ones before.
    func listen(to shortcuts: [Shortcut: Keystroke]) {
        for key in taken { UnregisterEventHotKey(key) }
        taken = shortcuts.compactMap { take($0.value, for: $0.key, options: 0) }
        if !taken.isEmpty, handler == nil { startHearing() }
    }

    /// False when another app asked to be the only one with this key. Most apps do not ask that, and then macOS does not tell.
    func isFree(_ key: Keystroke) -> Bool {
        guard let taken = take(key, for: .toggle, options: OptionBits(kEventHotKeyExclusive)) else { return false }
        UnregisterEventHotKey(taken)
        return true
    }

    private func take(_ key: Keystroke, for shortcut: Shortcut, options: OptionBits) -> EventHotKeyRef? {
        let id = EventHotKeyID(signature: 0x474C_4F53, id: UInt32(Shortcut.allCases.firstIndex(of: shortcut)!))
        var taken: EventHotKeyRef?
        let modifiers = Self.modifiers.reduce(UInt32(0)) { key.modifiers.contains($1.0) ? $0 | UInt32($1.1) : $0 }
        return RegisterEventHotKey(UInt32(key.code), modifiers, id, GetApplicationEventTarget(), options, &taken) == noErr ? taken : nil
    }

    private func startHearing() {
        var press = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, keys in
                var id = EventHotKeyID()
                GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &id)
                let index = Int(id.id)
                // These events come in on the main run loop.
                MainActor.assumeIsolated {
                    Unmanaged<HotKeys>.fromOpaque(keys!).takeUnretainedValue().onPress(Shortcut.allCases[index])
                }
                return noErr
            }, 1, &press, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    private static let modifiers = [(Modifiers.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey), (.fn, kEventKeyModifierFnMask)]

    /// The shortcuts of macOS itself that are switched on now, also the ones you changed in System Settings.
    static func ofMac() -> [Keystroke] {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let all = list?.takeRetainedValue() as? [[String: Any]] else { return unlisted }
        return unlisted + all.compactMap { item in
            guard item[kHISymbolicHotKeyEnabled] as? Bool == true, let held = item[kHISymbolicHotKeyModifiers] as? Int,
                  let code = (item[kHISymbolicHotKeyCode] as? Int).flatMap(UInt16.init(exactly:)) else { return nil }
            return Keystroke(pressed: code, with: Modifiers(modifiers.filter { held & $0.1 != 0 }.map(\.0)))
        }
    }

    /// Lock the screen, full screen, hide the other apps, quit, and close a window. macOS leaves these out of its list.
    private static var unlisted: [Keystroke] {
        [("Q", Modifiers([.control, .command])), ("F", [.control, .command]), ("H", [.option, .command]), ("Q", .command), ("W", .command)]
            .compactMap { letter, held in KeyNames.code(of: letter).map { Keystroke(code: $0, modifiers: held) } }
    }
}
