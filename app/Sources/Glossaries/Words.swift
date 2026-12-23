import Foundation
import GlossariesCore

/// Every word the app shows.
enum Words {
    static let appName = "Glossaries"
    static let close = "Close"
    static let quit = "Quit"
    static let allGlossaries = "All Glossaries"

    static let search = "Search"
    static let searchHint = "Find a glossary or a term"
    static func glossary(of terms: Int) -> String { "Glossary with \(terms) \(terms == 1 ? "term" : "terms")" }
    static let nothingFound = "Nothing here goes by that name, so try another word."

    static let key = "Dictation Key"
    static let mode = "How You Use It"
    static let press = "Press to start, press to stop"
    static let hold = "Hold while talking"
    static let startingSize = "Back to Original Size"
    static let chooseFolder = "Choose Folder…"

    static let permissionTitle = "Let the panel notice your dictation key"
    static let permissionReason = """
        macOS asks you to allow this under “Input Monitoring”. The app watches for your dictation key, and notices \
        your mouse so the panel can get out of the way. It never saves or sends what you type or where you click.
        """
    static let permissionMenuItem = "Allow Your Dictation Key…"
    static let permissionButton = "Open Settings"
    static let permissionHint = "Still here after switching it on? Quit and reopen the app."

    static let readyTitle = "You’re all set"
    static func ready(_ keyCode: UInt16, _ mode: PanelState.Mode) -> String {
        let name = keyName(keyCode)
        return switch mode {
        case .press: "Press \(name) and start talking. Your notes will be right here. Press it again and they’re gone."
        case .hold: "Hold \(name) and start talking. Your notes will be right here. Let go and they’re gone."
        }
    }

    static let greetingTitle = "Your notes are ready"
    static func greeting(_ keyCode: UInt16, _ mode: PanelState.Mode) -> String {
        "\(mode == .press ? "Press" : "Hold") \(keyName(keyCode)) and start talking."
    }

    static let noGlossariesTitle = "No glossaries here"
    static func noGlossaries(in folder: String) -> String {
        "As soon as there are glossaries in \(short(folder)), they show up here."
    }

    static let noFolderTitle = "Your glossaries are out of reach"
    static func noFolder(at folder: String) -> String {
        "The app can’t find \(short(folder)) right now, so choose your folder again if it moved."
    }

    private static func short(_ folder: String) -> String { (folder as NSString).abbreviatingWithTildeInPath }

    private static func keyName(_ code: UInt16) -> String { keys.first { $0.code == code }?.name ?? "your dictation key" }

    static let keys: [(code: UInt16, name: String)] = [
        (63, "Fn (🌐)"),
        (61, "Right Option ⌥"),
        (54, "Right Command ⌘"),
        (62, "Right Control ⌃"),
        (58, "Left Option ⌥"),
        (55, "Left Command ⌘"),
        (59, "Left Control ⌃"),
    ]
}
