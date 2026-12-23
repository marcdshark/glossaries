import AppKit
import GlossariesCore
import ServiceManagement
import SwiftUI

/// The settings. Unlike the panel this is a normal window: it takes the keyboard, and opening it makes the app active.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let onClose: () -> Void
    /// Made anew each time, so nothing goes on while it is closed.
    private var window: NSWindow?
    var isOpen: Bool { window != nil }

    init(model: AppModel, onClose: @escaping () -> Void) { (self.model, self.onClose) = (model, onClose) }

    func open() {
        let window = window ?? make()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func make() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model, login: OpenAtLogin(MacLogin()))))
        window.styleMask = [.titled, .closable]
        window.title = Words.settings
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    func windowDidResignKey(_ notification: Notification) { model.keys.lostKeyboard() }

    func windowWillClose(_ notification: Notification) {
        window = nil
        model.settingsClosed()
        onClose()
    }
}

/// The real one. macOS shows the app in System Settings, under Login Items.
private struct MacLogin: LoginItem {
    var status: LoginStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsYou
        default: .off
        }
    }

    func add() throws { try SMAppService.mainApp.register() }
    func remove() throws { try SMAppService.mainApp.unregister() }
}

struct SettingsView: View {
    @Bindable var model: AppModel
    let login: OpenAtLogin

    var body: some View {
        Form {
            folder
            Section(Words.dictationSection) {
                KeyRow(title: Words.key, use: .dictation, keys: model.keys)
                Picker(Words.mode, selection: $model.mode) {
                    Text(Words.press).tag(PanelState.Mode.press)
                    Text(Words.hold).tag(PanelState.Mode.hold)
                }
            }
            Section {
                Picker(Words.textSize, selection: $model.textSize) {
                    ForEach(TextSize.allCases, id: \.self) { Text(Words.name(of: $0)).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section {
                ForEach(Shortcut.allCases, id: \.self) { KeyRow(title: Words.name(of: $0), use: .shortcut($0), keys: model.keys) }
            } header: {
                Text(Words.shortcuts)
            } footer: {
                Text(Words.shortcutsHint).font(.callout).foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            Section { openAtLogin }
        }
        .formStyle(.grouped)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
        // You can change it in System Settings while this is open.
        .task {
            while !Task.isCancelled {
                login.look()
                try? await Task.sleep(for: Tuning.loginLook)
            }
        }
    }

    private var folder: some View {
        Section(Words.glossaries) {
            LabeledContent {
                Button(Words.showInFinder) { NSWorkspace.shared.activateFileViewerSelecting([model.folder]) }
                    .disabled(model.library.folder != .found)
                Button(Words.chooseFolder, action: model.chooseFolder)
            } label: {
                Text(Words.path(of: model.folder)).lineLimit(1).truncationMode(.middle).help(model.folder.path)
                Text(Words.state(of: model.library))
            }
            if model.ours.isOurs {
                LabeledContent {
                    Button(Words.getLatest, action: model.ours.getLatest).disabled(model.ours.note == .getting)
                } label: {
                    Text(Words.ours)
                    Text(model.ours.note.map(Words.note) ?? Words.looksDaily)
                }
            } else if model.library.folder == .found {
                Text(Words.notOurs).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var openAtLogin: some View {
        LabeledContent {
            if login.status == .needsYou { Button(Words.openSystemSettings, action: SMAppService.openSystemSettingsLoginItems) }
            Toggle(Words.openAtLogin, isOn: Binding { login.status == .on } set: { login.set($0) })
                .labelsHidden().toggleStyle(.switch).controlSize(.mini)
        } label: {
            Text(Words.openAtLogin)
            if login.status == .needsYou { Text(Words.loginNeedsYou) } else if login.failed { Text(Words.loginFailed) }
        }
    }
}

/// One key you can choose by pressing it.
private struct KeyRow: View {
    let title: String
    let use: KeyUse
    let keys: Keys

    var body: some View {
        LabeledContent {
            if keys.choosing == use {
                Text(keys.found.map(KeyNames.name) ?? Words.pressKey).foregroundStyle(.tint)
                Button(Words.cancel, action: keys.cancel)
            } else {
                Button(keys.key(for: use).map(KeyNames.name) ?? Words.noShortcut) { keys.choose(for: use) }
                    .accessibilityHint(Words.pressKey)
                if case .shortcut(let shortcut) = use, keys.shortcuts[shortcut] != nil {
                    Button { keys.remove(shortcut) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Words.removeShortcut)
                }
            }
        } label: {
            Text(title)
            if let refusal = keys.refusal, refusal.use == use { Text(Words.refused(refusal.key, refusal.why)) }
        }
    }
}
