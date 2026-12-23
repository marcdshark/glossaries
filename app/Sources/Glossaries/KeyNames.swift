import Carbon.HIToolbox
import GlossariesCore

/// What is printed on the keys, on the keyboard you use.
@MainActor
enum KeyNames {
    static func name(of key: Keystroke) -> String {
        if DictationKey.modifierKeys[key.code] != nil { return Words.modifierKeys[key.code] ?? "" }
        let symbols: [(Modifiers, String)] = [(.fn, "Fn "), (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return symbols.filter { key.modifiers.contains($0.0) }.map(\.1).joined() + (special[key.code] ?? letter(key.code))
    }

    /// The key with this letter on it. It has another place on some keyboards.
    static func code(of letter: String) -> UInt16? { (0..<50).first { self.letter($0) == letter } }

    private static func letter(_ code: UInt16) -> String {
        let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
        guard let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let layout = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0, text = [UniChar](repeating: 0, count: 4)
        layout.withUnsafeBytes {
            _ = UCKeyTranslate(
                $0.bindMemory(to: UCKeyboardLayout.self).baseAddress, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, text.count, &length, &text)
        }
        let name = String(utf16CodeUnits: text, count: length).uppercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return name.isEmpty ? "?" : name
    }

    private static let special: [UInt16: String] = {
        let functionKeys: [UInt16] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90]
        let others: [UInt16: String] = [
            36: "↩", 76: "⌤", 48: "⇥", 49: "Space", 51: "⌫", 117: "⌦", 53: "Esc", 123: "←", 124: "→", 125: "↓", 126: "↑",
            115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        ]
        return Dictionary(uniqueKeysWithValues: functionKeys.enumerated().map { ($1, "F\($0 + 1)") }).merging(others) { first, _ in first }
    }()
}
