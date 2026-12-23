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

    static let offerTitle = "Start with our glossaries"
    static func offer(at folder: String) -> String {
        "They cover everything from film to fundraising. One click puts them in \(short(folder)), and from then on they’re yours to change. Or make your own with your agent."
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
            "You now see our glossaries in \(short(installed.folder.path)), and “\(chooseFolder)” in the menu bar takes you back to \(short(left.path))."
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
        "Start with ours, or make your own with your agent. What you put in \(short(folder)) yourself shows up here too."
    }

    static let noFolderTitle = "Your glossaries are out of reach"
    static func noFolder(at folder: String, why: FolderContents.Folder) -> String {
        switch why {
        case .refused: "Your Mac doesn’t let the app open \(short(folder)), so choose it again to allow it."
        case .failed: "The app can’t open \(short(folder)) right now, so check the disk it is on."
        default: "The app can’t find \(short(folder)) right now, so choose it again if it moved, or start fresh with ours."
        }
    }

    // Making your own with your agent. What the agent reads is in AgentMessage.swift.
    static let makeOwn = "Make Your Own"
    static let addOrEdit = "Add or Edit Your Glossaries…"
    static let ownTitle = "Let your agent write them"
    static let own = "Copy our message and paste it to your agent. It asks what you want, and can start from notes you already have."
    static let copyMessage = "Copy the Message"
    static let copiedTitle = "Copied. Now paste it to your agent"
    static let copied = "Claude Code, Codex or any other agent that can save files on your Mac. It asks a few easy questions. You can close this, and find what it makes here later."
    static let waitingTitle = "Waiting for your first glossary"
    static let waiting = "You can use it here as soon as your agent has made it. Lost the message? Copy it again and paste it to your agent."
    static let straysTitle = "Your agent saved something else"
    static let strays = "The app can’t show the files in your folder, so ask your agent to check where and how it saved them."
    static let movedTitle = "Your folder changed"
    static let moved = "The message you copied still names the old one, so copy it again and paste it to your agent."
    static let copyAgain = "Copy Again"
    static let noNewFolder = "The app can’t make a folder for your glossaries right now, so check whether your disk is full."
    static let back = "Back"

    static let openingTitle = "One moment"
    static let opening = "Your glossaries are still opening."
    static let folderTooWide = "Your whole home folder is too much to keep an eye on, so choose the folder with your glossaries in it."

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
