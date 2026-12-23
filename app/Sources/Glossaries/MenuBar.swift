import AppKit
import GlossariesCore

/// The icon in the menu bar. A click shows or hides your notes, and a right click opens a short menu.
@MainActor
final class MenuBar: NSObject {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    init(model: AppModel) {
        self.model = model
        super.init()
        item.button?.image = NSImage(systemSymbolName: "text.book.closed", accessibilityDescription: Words.appName)
        item.button?.toolTip = Words.menuBarHint
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        guard event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true else { return model.toggle() }
        // Only for this moment, or every click would open it.
        item.menu = Self.menu(for: model)
        item.button?.performClick(nil)
        item.menu = nil
    }

    static func menu(for model: AppModel) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ title: String, key: String = "", isEnabled: Bool = true, _ act: @escaping () -> Void) {
            menu.addItem(Item(title, key: key, isEnabled: isEnabled, act))
        }
        add(Words.addOrEdit, isEnabled: model.setup.step == nil && model.library.folder != .unread && !model.ours.isInstalling, model.addOrEdit)
        if model.ownSize != OwnSize() { add(Words.startingSize, model.backToStartingSize) }
        add(Words.openSettings, key: ",", model.openSettings)
        menu.addItem(.separator())
        add(Words.quit, key: "q") { NSApp.terminate(nil) }
        return menu
    }

    /// The app's own menu. It shows nowhere, but without it copy, paste, close and quit do nothing in search and in the settings.
    static func keys(for model: AppModel) -> NSMenu {
        let app = NSMenu(), edit = NSMenu(), all = NSMenu()
        app.addItem(Item(Words.openSettings, key: ",", isEnabled: true, model.openSettings))
        app.addItem(withTitle: Words.close, action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: Words.quit, action: #selector(NSApplication.terminate), keyEquivalent: "q")
        for (action, key) in [("undo:", "z"), ("redo:", "Z"), ("cut:", "x"), ("copy:", "c"), ("paste:", "v"), ("selectAll:", "a")] {
            edit.addItem(withTitle: action, action: Selector(action), keyEquivalent: key)
        }
        for menu in [app, edit] { all.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = menu }
        return all
    }

    private final class Item: NSMenuItem {
        private let act: () -> Void

        init(_ title: String, key: String, isEnabled: Bool, _ act: @escaping () -> Void) {
            self.act = act
            super.init(title: title, action: #selector(chosen), keyEquivalent: key)
            target = self
            self.isEnabled = isEnabled
        }

        required init(coder: NSCoder) { fatalError("not from a file") }

        @objc private func chosen() { act() }
    }
}
