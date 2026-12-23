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
            Menu(Words.glossary) {
                ForEach(areas, id: \.self) { area in
                    Picker(area.capitalized, selection: $model.glossaryID) {
                        ForEach(model.glossaries.filter { $0.area == area }) { Text($0.name).tag($0.id) }
                    }
                }
            }
            Button(Words.chooseFolder, action: chooseFolder)
            Button(Words.startingSize, action: model.backToStartingSize).disabled(model.ownSize == OwnSize())
            Divider()
            Button(Words.quit) { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "text.book.closed").accessibilityLabel(Words.appName)
        }
    }

    private var areas: [String] { Set(model.glossaries.map(\.area)).sorted() }

    private func chooseFolder() {
        let chooser = NSOpenPanel()
        chooser.canChooseDirectories = true
        chooser.canChooseFiles = false
        chooser.directoryURL = model.folder
        NSApp.activate()
        if chooser.runModal() == .OK, let folder = chooser.url { model.folder = folder }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    /// Opening the app while it already runs looks the same as starting it.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        model.welcome()
        return false
    }
}
