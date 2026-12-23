import AppKit
import GlossariesCore
import Observation

/// Your dictation key and your shortcuts. You choose one by pressing it, and until you did the panel does not react to any key.
@MainActor
@Observable
final class Keys {
    struct Refusal {
        let use: KeyUse
        let key: Keystroke
        let why: KeyTrouble
    }

    private(set) var dictation: Keystroke
    /// You pressed it yourself. Until then it is Fn.
    private(set) var isChosen: Bool
    private(set) var shortcuts: [Shortcut: Keystroke]
    /// What you are choosing a key for now.
    private(set) var choosing: KeyUse?
    /// What you hold while you choose.
    var found: Keystroke? { recorder?.found }
    /// Stays until you choose again.
    private(set) var refusal: Refusal?

    private var recorder: KeyRecorder?
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let onChoosing: () -> Void
    @ObservationIgnored private let onDictationKey: () -> Void
    /// It no longer waits for a key, so whatever took the keyboard for it can give that back.
    @ObservationIgnored var onStop: () -> Void = {}
    @ObservationIgnored private let hotKeys: HotKeys

    init(
        defaults: UserDefaults, onChoosing: @escaping () -> Void, onDictationKey: @escaping () -> Void,
        onShortcut: @escaping (Shortcut) -> Void
    ) {
        (self.defaults, self.onChoosing, self.onDictationKey) = (defaults, onChoosing, onDictationKey)
        hotKeys = HotKeys(onPress: onShortcut)
        let code = defaults.object(forKey: "keyCode") == nil ? nil : UInt16(exactly: defaults.integer(forKey: "keyCode"))
        dictation = Keystroke(code: code ?? 63, modifiers: Modifiers(rawValue: code == nil ? 0 : defaults.integer(forKey: "keyModifiers")))
        isChosen = code != nil
        let saved = defaults.dictionary(forKey: "shortcuts") as? [String: [Int]] ?? [:]
        shortcuts = saved.reduce(into: [:]) { shortcuts, item in
            guard let shortcut = Shortcut(rawValue: item.key), item.value.count == 2, let code = UInt16(exactly: item.value[0]) else { return }
            shortcuts[shortcut] = Keystroke(code: code, modifiers: Modifiers(rawValue: item.value[1]))
        }
        hotKeys.listen(to: shortcuts)
    }

    func key(for use: KeyUse) -> Keystroke? {
        switch use {
        case .dictation: dictation
        case .shortcut(let shortcut): shortcuts[shortcut]
        }
    }

    /// The next key you press in this app is the one.
    func choose(for use: KeyUse) {
        (choosing, recorder, refusal) = (use, KeyRecorder(for: use), nil)
        onChoosing()
        // Or pressing the one you have now would do what it is for.
        hotKeys.listen(to: [:])
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            if let event = event.cgEvent, let key = KeyListener.keyEvent(event.type, event) { self?.handle(key) }
            return nil
        }
    }

    func cancel() {
        guard choosing != nil else { return }
        stop()
        hotKeys.listen(to: shortcuts)
    }

    /// Every way out goes through here, also when you did choose one.
    private func stop() {
        (choosing, recorder) = (nil, nil)
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        onStop()
    }

    func remove(_ shortcut: Shortcut) {
        stop()
        (shortcuts[shortcut], refusal) = (nil, nil)
        save()
    }

    /// The listener for the dictation key also hears what macOS keeps to itself, such as the key for Spotlight. So the app can say why not.
    func heardAnywhere(_ event: PanelState.Event) {
        // Only with a modifier. Any other key comes to the window anyway, and must still be kept from it there.
        if case .keyDown(let code, let held, _) = event, !held.isEmpty, DictationKey.modifierKeys[code] == nil { handle(event) }
    }

    /// Something else has the keyboard now, maybe because of what you pressed.
    func lostKeyboard() {
        if let use = choosing, let key = recorder?.foundOnLosingKeyboard { take(key, for: use) }
        cancel()
    }

    private func handle(_ event: PanelState.Event) {
        guard let use = choosing else { return }
        switch recorder?.handle(event) {
        case .recorded(let key): take(key, for: use)
        case .cancelled:
            refusal = nil
            cancel()
        case nil: break
        }
    }

    /// After a refusal you can press another one straight away.
    private func take(_ key: Keystroke, for use: KeyUse) {
        let rules = KeyRules(dictation: dictation, shortcuts: shortcuts, mac: HotKeys.ofMac(), editing: KeyNames.editing)
        let why = !KeyNames.isKnown(key) ? .nameless
            : rules.trouble(with: key, for: use) ?? (use == .dictation || hotKeys.isFree(key) ? nil : .otherApp)
        if let why {
            refusal = Refusal(use: use, key: key, why: why)
            return
        }
        refusal = nil
        switch use {
        case .dictation: (dictation, isChosen) = (key, true)
        case .shortcut(let shortcut): shortcuts[shortcut] = key
        }
        stop()
        save()
        if use == .dictation { onDictationKey() }
    }

    private func save() {
        if isChosen {
            defaults.set(Int(dictation.code), forKey: "keyCode")
            defaults.set(dictation.modifiers.rawValue, forKey: "keyModifiers")
        }
        defaults.set(Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.rawValue, [Int($1.code), $1.modifiers.rawValue]) }), forKey: "shortcuts")
        hotKeys.listen(to: shortcuts)
    }
}
