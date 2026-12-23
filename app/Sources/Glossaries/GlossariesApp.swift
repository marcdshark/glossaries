import AppKit
import GlossariesCore
import SwiftUI

@main
struct GlossariesApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    private var model: AppModel { delegate.model }

    var body: some Scene {
        @Bindable var model = model
        MenuBarExtra {
            if !model.isAllowed {
                Button(Words.permissionMenuItem, action: model.open)
                Divider()
            }
            Picker(Words.key, selection: $model.keyCode) {
                ForEach(Words.keys, id: \.code) { Text($0.name).tag($0.code) }
            }
            Picker(Words.mode, selection: $model.mode) {
                Text(Words.press).tag(PanelState.Mode.press)
                Text(Words.hold).tag(PanelState.Mode.hold)
            }
            // It answers in the full list, and that is not there without glossaries.
            if model.ours.isOurs, !model.glossaries.isEmpty {
                Button(Words.getLatest, action: model.getLatest).disabled(model.ours.note == .getting)
            }
            Button(Words.addOrEdit, action: model.addOrEdit)
                .disabled(model.library.folder == .unread || model.ours.isInstalling)
            Button(Words.chooseFolder, action: delegate.chooseFolder)
            Button(Words.startingSize, action: model.backToStartingSize).disabled(model.ownSize == OwnSize())
            Divider()
            Button(Words.quit) { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "text.book.closed").accessibilityLabel(Words.appName)
        }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSOpenSavePanelDelegate {
    let model = AppModel()
    /// The app you were in last. At the start that is the one with the menu bar, because this app may already be in front but never has one.
    private var yours = NSWorkspace.shared.menuBarOwningApplication
    private var isChoosing = false

    override init() {
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(lookAgain), name: name, object: nil)
        }
        model.chooseFolder = { [weak self] in self?.chooseFolder() }
    }

    @objc private func lookAgain() { model.lookAgain() }

    @objc private func appChanged(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if let app, app != .current { yours = app }
    }

    /// Only choosing a folder needs this app to be the active one. Starting it, or opening it again, also makes it active,
    /// and then the keyboard would go nowhere.
    func applicationDidBecomeActive(_ notification: Notification) {
        if !isChoosing { giveBack() }
    }

    private func giveBack() {
        guard NSApp.isActive, let yours, yours != .current else { return }
        NSApp.yieldActivation(to: yours)
        yours.activate(from: .current, options: [])
    }

    func chooseFolder() {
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
        giveBack()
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
