import AppKit
import GlossariesCore

/// All windows are AppKit's, because they decide themselves whether they take the keyboard.
@main
enum GlossariesApp {
    @MainActor static func main() {
        let app = NSApplication.shared, delegate = AppDelegate()
        app.delegate = delegate
        // The app itself does not hold on to it.
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSOpenSavePanelDelegate {
    let model = AppModel()
    /// The app you were in last. At the start that is the one with the menu bar, because this app may already be in front but never has one.
    private var yours = NSWorkspace.shared.menuBarOwningApplication
    private var isChoosing = false
    private lazy var settings = SettingsWindow(model: model) { [weak self] in self?.giveBack() }
    private var menuBar: MenuBar?

    override init() {
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(lookAgain), name: name, object: nil)
        }
        model.chooseFolder = { [weak self] in self?.chooseFolder() }
        model.openSettings = { [weak self] in self?.settings.open() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MenuBar.keys(for: model)
        menuBar = MenuBar(model: model)
    }

    @objc private func lookAgain() { model.lookAgain() }

    @objc private func appChanged(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if let app, app != .current { yours = app }
    }

    /// Only the settings and choosing a folder need this app to be the active one. Starting it, or opening it again, also makes
    /// it active, and then the keyboard would go nowhere.
    func applicationDidBecomeActive(_ notification: Notification) {
        if !isChoosing, !settings.isOpen { giveBack() }
    }

    private func giveBack() {
        guard NSApp.isActive else { return }
        // If you quit that app, the one that has the menu bar now.
        let next = [yours, NSWorkspace.shared.menuBarOwningApplication].compactMap { $0 }.first { !$0.isTerminated && $0 != .current }
        guard let yours = next else { return NSApp.deactivate() }
        NSApp.yieldActivation(to: yours)
        yours.activate(from: .current, options: [])
    }

    func chooseFolder() {
        // The settings may also be open behind the app you are in.
        let isInSettings = settings.isKey
        let chooser = NSOpenPanel()
        chooser.canChooseDirectories = true
        chooser.canChooseFiles = false
        chooser.delegate = self
        // For a folder that is gone, starts where it was, because it may only have another name now.
        chooser.directoryURL = sequence(first: model.folder) { $0.deletingLastPathComponent() }
            .first { $0.path == "/" || FileManager.default.fileExists(atPath: $0.path) }
        isChoosing = true
        NSApp.activate()
        if chooser.runModal() == .OK, let folder = chooser.url { model.folder = folder }
        isChoosing = false
        if !isInSettings { giveBack() }
    }

    /// macOS shows the sentence, and you can choose another one.
    func panel(_ sender: Any, validate url: URL) throws {
        if FolderWatch.isTooWide(url) { throw CocoaError(.fileReadUnknown,userInfo: [NSLocalizedDescriptionKey: Words.folderTooWide]) }
    }

    /// Opening the app while it already runs looks the same as starting it.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        model.welcome()
        return false
    }
}
