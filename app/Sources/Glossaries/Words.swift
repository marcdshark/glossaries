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

    static let menuBarHint = "Click for your glossaries, right-click for more"
    static let openSettings = "Settings…"

    // The settings.
    static let settings = "Settings"
    static let glossaries = "Glossaries"
    static let showInFinder = "Show in Finder"
    static func path(of folder: URL) -> String { short(folder.path) }
    static func state(of library: Library) -> String {
        switch library.folder {
        case .unread: opening
        case .found: count(library.glossaries.count, "glossary", "glossaries")
        case .missing: "It isn’t there right now"
        case .refused: "Your Mac doesn’t let the app open it, so choose it again"
        case .failed: "The app can’t open it right now"
        }
    }
    static let ours = "Our glossaries"
    static let looksDaily = "The app looks once a day whether there are new ones"
    static let notOurs = "This folder is all yours. The app only reads it, so there is nothing to update."
    static let dictationSection = "Dictation"
    static let key = "Your dictation key"
    static let mode = "How you use it"
    static let press = "Press to start and to stop"
    static let hold = "Hold while talking"
    static let textSize = "Text size"
    static func name(of size: TextSize) -> String {
        switch size {
        case .small: "Small"
        case .normal: "Normal"
        case .large: "Large"
        case .largest: "Largest"
        }
    }
    static let shortcuts = "Shortcuts"
    static let shortcutsHint = "You don’t need any. If one does two things at once, another app uses it too, so pick a different one."
    static func name(of shortcut: Shortcut) -> String {
        switch shortcut {
        case .toggle: "Show or hide your glossaries"
        case .search: "Search"
        case .previous: "Previous glossary"
        case .next: "Next glossary"
        }
    }
    static let noShortcut = "None"
    static let removeShortcut = "Remove Shortcut"
    static let pressKey = "Press the key you want…"
    static let cancel = "Cancel"
    @MainActor static func refused(_ key: Keystroke, _ why: KeyTrouble) -> String {
        let name = KeyNames.name(of: key)
        return switch why {
        case .typing: "You need \(name) for typing, so pick another one."
        case .apps: "Your apps use \(name) themselves, so use two of ⌃, ⌥ and ⌘, or a function key."
        case .editing: "\(name) is for things like copying and pasting, so pick another one."
        case .mac: "Your Mac already uses \(name), so pick another one."
        case .dictation: "\(name) is your dictation key, so pick another one."
        case .shortcut(let other): "You already use \(name) for “\(self.name(of: other))”."
        case .otherApp: "Another app already has \(name), so pick another one."
        case .nameless: "The app doesn’t know what that key is called, so pick another one."
        }
    }
    static let openAtLogin = "Open at login"
    static let loginNeedsYou = "Switched off in System Settings, and only you can switch it on there"
    static let loginFailed = "Your Mac didn’t change it, so try again in a moment"
    static let openSystemSettings = "Open System Settings"

    static let startingSize = "Back to Original Size"
    static let chooseFolder = "Choose Folder…"

    // The four steps of the first time.
    static func step(_ step: Int, of all: Int) -> String { "Step \(step) of \(all)" }
    static let next = "Next"

    static let setupTitle = "The right words, while you talk"
    static let setupReason = "While you dictate, this panel shows expert words for you to say. Such a list is called a glossary. Ours, or your own?"
    static let useOursReason = "Ready-made lists on many topics. You get them all."
    static let lookFirst = "See Them Online"
    static let repo = URL(string: "https://github.com/marcdshark/glossaries")!
    static let makeOwnReason = "An AI assistant on your Mac makes them with you, on any topic."
    static let haveFolder = "I Already Have Glossaries…"
    static let emptyFolder = "There are no glossaries in that folder. Choose another one, or pick one of these."
    static let setupCopiedTitle = "Message copied"
    static let setupCopied = "Paste it to an AI assistant that can save files on your Mac, such as Claude Code or Codex. One in your browser can’t. Go on here while it works, or go back and use ours."

    static let keyTitle = "Press your dictation key"
    static let keyReason = "The one that starts your dictation app. This panel then opens with the same key."
    static let keyWaiting = "Waiting for your key"
    static let keyClick = "Click Here, Then Press Your Key"
    static let keyHint = "Did your dictation app start listening? That’s fine, just stop it again."
    static let keyHelp = "Nothing happens, or the wrong key? Quit your dictation app for a moment and press the key here. A key you press twice doesn’t work yet, so pick another one in that app."
    static let modeTitle = "How do you use it?"
    static let otherKey = "That’s Not My Key"

    static let permissionTitle = "Let the panel notice your key everywhere"
    @MainActor static func permissionReason(_ key: Keystroke) -> String {
        "So it can open in any app when you use \(KeyNames.name(of: key)), and fade when you move your mouse. It can’t hear you, and never saves or sends what you type or click."
    }
    static let permissionHint = "Switch on Glossaries in the list called Input Monitoring. If your Mac asks to reopen the app, let it."
    static let reopen = "It’s On? Reopen the App"
    static let brokenTitle = "Your dictation key stopped working"
    static let fixKey = "Your dictation key stopped working…"
    static let broken = "Your Mac no longer lets the panel notice it. That can happen after an update."
    static let brokenHint = "Switch on Glossaries in the list. Is it on already? Select it, click −, then click + and choose the app again."

    static let tryTitle = "Now try it"
    static func tryIt(_ mode: PanelState.Mode) -> String {
        switch mode {
        case .press: "Press your key and talk. Your dictation app still types what you say, and your glossaries show up right here until you press it again."
        case .hold: "Hold your key and talk. Your dictation app still types what you say, and your glossaries show up right here until you let go."
        }
    }

    static let greetingTitle = "Your glossaries are ready"
    @MainActor static func greeting(_ key: Keystroke, _ mode: PanelState.Mode) -> String {
        "\(mode == .press ? "Press" : "Hold") \(KeyNames.name(of: key)) and start talking."
    }

    static let useOurs = "Use Our Glossaries"
    static let gettingTitle = "Getting your glossaries"
    static let getting = "This only takes a few seconds."
    static let tryAgain = "Try Again"

    static let troubleTitle = "That didn’t work"
    static func trouble(_ trouble: Trouble) -> String {
        switch trouble {
        case .offline: "You seem to be offline, so try again when you have internet."
        case .noAnswer: "Our glossaries didn’t come through, so try again in a moment."
        case .diskFull: "Your disk is full, so make some room and try again."
        case .noAccess: "The app can’t save in that folder right now, so check it and try again."
        }
    }

    static let getLatest = "Get Latest Glossaries"

    /// The line at the top of the full list.
    static func note(_ note: Ours.Note) -> String {
        switch note {
        case .news(let news):
            switch (news.new, news.updated) {
            case (let new, 0): count(new, "new glossary", "new glossaries")
            case (0, let updated): count(updated, "glossary has an update", "glossaries have an update")
            case (let new, let updated): count(new, "new glossary", "new glossaries") + " and " + count(updated, "update", "updates")
            }
        case .getting: "Getting the latest…"
        case .installed(let installed, let left?):
            "You now see our glossaries in \(short(installed.folder.path)). To go back to \(short(left.path)), choose it in the settings."
        case .installed(let installed, nil): "\(installed.count) glossaries, all yours to change. They’re in \(short(installed.folder.path))."
        case .done(let outcome): done(outcome)
        case .failed(let trouble): self.trouble(trouble)
        }
    }

    static func button(_ note: Ours.Note) -> String? {
        switch note {
        case .news(let news): news.new > 0 ? "Add" : "Update"
        case .failed: tryAgain
        case .done(let outcome): outcome.failed.isEmpty ? nil : tryAgain
        case .getting, .installed: nil
        }
    }

    /// Such as: Added 10 glossaries, updated Swift, kept your own Finance and left out Poker, which you deleted.
    private static func done(_ outcome: Outcome) -> String {
        var parts = [
            some(outcome.added, "glossaries").map { "added \($0)" },
            some(outcome.updated, outcome.added.count > 2 ? "" : "glossaries").map { "updated \($0)" },
            names(outcome.kept).map { "kept your own \($0)" }, names(outcome.gone).map { "left out \($0), which you deleted" },
        ].compactMap { $0 }
        if outcome.added.isEmpty, outcome.updated.isEmpty, outcome.failed.isEmpty, outcome.aside.isEmpty {
            parts.insert("you have the latest", at: 0)
        }
        let all = parts.formatted(.list(type: .and).locale(Locale(identifier: "en_GB")))
        let failed = names(outcome.failed).map { "couldn’t save \($0)" }
        let sentence = [all.isEmpty ? nil : all, failed].compactMap { $0 }.joined(separator: ", but ")
        return ([sentence.prefix(1).uppercased() + sentence.dropFirst()] + outcome.aside.map { "What you just saved is now in \(short($0.path))" })
            .filter { !$0.isEmpty }.map { $0 + "." }.joined(separator: " ")
    }

    /// By name when there are only a few.
    private static func some(_ names: [String], _ what: String) -> String? {
        names.count > 2 ? "\(names.count) \(what)".trimmingCharacters(in: .whitespaces) : self.names(names)
    }

    private static func names(_ names: [String]) -> String? {
        let most = 3, rest = names.count - most
        let shown = names.prefix(most) + (rest > 0 ? ["\(rest) more"] : [])
        return names.isEmpty ? nil : shown.formatted(.list(type: .and).locale(Locale(identifier: "en_GB")))
    }

    private static func count(_ number: Int, _ one: String, _ more: String) -> String { "\(number) \(number == 1 ? one : more)" }

    static let noGlossariesTitle = "No glossaries here"
    static func noGlossaries(in folder: String) -> String {
        "Start with ours, or make your own with your AI assistant. What you put in \(short(folder)) yourself shows up here too."
    }

    static let noFolderTitle = "Your glossaries are out of reach"
    static func noFolder(at folder: String, why: FolderContents.Folder) -> String {
        switch why {
        case .refused: "Your Mac doesn’t let the app open \(short(folder)), so choose it again to allow it."
        case .failed: "The app can’t open \(short(folder)) right now, so check the disk it is on."
        default: "The app can’t find \(short(folder)) right now, so choose it again if it moved, or use ours instead."
        }
    }

    // Making your own with your agent. What the agent reads is in AgentMessage.swift.
    static let makeOwn = "Make Your Own"
    static let addOrEdit = "Add or Edit Your Glossaries…"
    static let ownTitle = "Let your AI assistant write them"
    static let own = "Copy our message and paste it to your AI assistant. It asks what you want, and can start from notes you already have."
    static let copyMessage = "Copy the Message"
    static let copiedTitle = "Copied. Now paste it to your AI assistant"
    static let copied = "Claude Code, Codex or any other AI assistant that can save files on your Mac. It asks a few easy questions. You can close this, and find what it makes here later."
    static let waitingTitle = "Waiting for your first glossary"
    static let waiting = "Once your AI assistant has made it, you can open it here. Didn’t paste the message yet, or lost it? Copy it again."
    static let straysTitle = "Your AI assistant saved something else"
    static let strays = "The app can’t show the files in your folder, so ask it to check where and how it saved them."
    static let movedTitle = "Your folder changed"
    static let moved = "The message you copied still names the old one, so copy it again and paste it to your AI assistant."
    static let copyAgain = "Copy Again"
    static let noNewFolder = "The app can’t make a folder for your glossaries right now, so check whether your disk is full."
    static let back = "Back"

    static let openingTitle = "One moment"
    static let opening = "Your glossaries are still opening."
    static let folderTooWide = "Your whole home folder is too much to keep an eye on, so choose the folder with your glossaries in it."

    private static func short(_ folder: String) -> String { (folder as NSString).abbreviatingWithTildeInPath }

    /// By key code. The other keys are in KeyNames.swift.
    static let modifierKeys: [UInt16: String] = [
        63: "Fn (🌐)",
        61: "Right Option ⌥", 58: "Left Option ⌥",
        54: "Right Command ⌘", 55: "Left Command ⌘",
        62: "Right Control ⌃", 59: "Left Control ⌃",
        60: "Right Shift ⇧", 56: "Left Shift ⇧",
    ]
}
