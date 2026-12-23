import Carbon.HIToolbox
import GlossariesCore

/// What is printed on the keys, on the keyboard you use.
@MainActor
enum KeyNames {
    static func name(of key: Keystroke) -> String {
        if DictationKey.modifierKeys[key.code] != nil { return Words.modifierKeys[key.code] ?? "" }
        let symbols: [(Modifiers, String)] = [(.fn, "Fn "), (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return symbols.filter { key.modifiers.contains($0.0) }.map(\.1).joined() + (special[key.code] ?? letter(key.code) ?? "?")
    }

    /// False for a key without a name, such as some extra ones on other keyboards.
    static func isKnown(_ key: Keystroke) -> Bool { DictationKey.modifierKeys[key.code] != nil || special[key.code] != nil || letter(key.code) != nil }

    /// The key with this letter on it. It has another place on some keyboards.
    static func code(of letter: String) -> UInt16? { (0..<50).first { self.letter($0) == letter } }

    /// Undo, cut, copy, paste and select all.
    static var editing: [UInt16] { ["Z", "X", "C", "V", "A"].compactMap(code) }

    private static func letter(_ code: UInt16) -> String? {
        let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
        guard let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let layout = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0, text = [UniChar](repeating: 0, count: 4)
        layout.withUnsafeBytes {
            _ = UCKeyTranslate(
                $0.bindMemory(to: UCKeyboardLayout.self).baseAddress, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, text.count, &length, &text)
        }
        let name = String(utf16CodeUnits: text, count: length).uppercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return name.isEmpty ? nil : name
    }

    private static let special: [UInt16: String] = {
        let others: [UInt16: String] = [
            36: "↩", 76: "⌤", 48: "⇥", 49: "Space", 51: "⌫", 117: "⌦", 53: "Esc", 123: "←", 124: "→", 125: "↓", 126: "↑",
            115: "↖", 119: "↘", 116: "⇞", 121: "⇟", 114: "Help", 176: "Microphone", 102: "英数", 104: "かな",
        ]
        return Dictionary(uniqueKeysWithValues: DictationKey.functionKeys.enumerated().map { ($1, "F\($0 + 1)") }).merging(others) { first, _ in first }
    }()
}
