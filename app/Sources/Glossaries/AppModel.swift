import AppKit
import GlossariesCore
import Observation

/// Connects the key, the panel state, the glossaries and the saved choices.
@MainActor
@Observable
final class AppModel {
    /// How long a modifier must be held alone before it counts as dictating, so Fn+arrow does not flash the panel.
    private static let holdDelay: Duration = .milliseconds(250)

    private(set) var glossaries: [Glossary] = []
    private(set) var isAllowed = false

    var folder: URL { didSet { defaults.set(folder.path, forKey: "folder"); readFolder() } }
    var glossaryID: String { didSet { defaults.set(glossaryID, forKey: "glossary") } }
    var keyCode: UInt16 { didSet { defaults.set(Int(keyCode), forKey: "keyCode"); resetState() } }
    var mode: PanelState.Mode { didSet { defaults.set(mode.rawValue, forKey: "mode"); resetState() } }

    /// The one that was open last, or the first.
    var glossary: Glossary? { glossaries.first { $0.id == glossaryID } ?? glossaries.first }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var state: PanelState
    @ObservationIgnored private var holdTimer: Task<Void, Never>?
    @ObservationIgnored private var listener: KeyListener?
    @ObservationIgnored private lazy var panel = Panel(model: self)

    init() {
        folder = defaults.string(forKey: "folder").map { URL(filePath: $0) }
            ?? .homeDirectory.appending(path: "Glossaries")
        glossaryID = defaults.string(forKey: "glossary") ?? ""
        keyCode = (defaults.object(forKey: "keyCode") == nil ? nil : UInt16(exactly: defaults.integer(forKey: "keyCode"))) ?? 63
        mode = defaults.string(forKey: "mode").flatMap(PanelState.Mode.init) ?? .press
        state = PanelState(key: DictationKey(code: 0), mode: .press)
        resetState()
        readFolder()
        Task { await listen() }
    }

    func open() { handle(.open) }
    func close() { handle(.close) }

    /// Adds the app to the Input Monitoring list, then opens that list.
    func askPermission() {
        CGRequestListenEventAccess()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    /// Starts listening, or shows why it cannot and keeps trying until the permission is there.
    private func listen() async {
        startListening()
        if isAllowed { return }
        handle(.open)
        while !isAllowed {
            try? await Task.sleep(for: .seconds(1))
            startListening()
        }
        handle(.close)
    }

    private func startListening() {
        guard KeyListener.isAllowed else { return }
        listener = KeyListener(
            onEvent: { [weak self] in self?.handle($0) },
            onGap: { [weak self] in
                guard let self, !KeyListener.isDown(keyCode) else { return }
                handle(.keyUp(keyCode))
            })
        isAllowed = listener != nil
    }

    private func readFolder() { glossaries = Glossary.read(folder: folder) }

    private func resetState() {
        // The permission message stays up while you choose your key.
        let keepsMessage = !isAllowed && state.appearance != .hidden
        state = PanelState(key: DictationKey(code: keyCode), mode: mode)
        handle(keepsMessage ? .open : .close)
    }

    private func handle(_ event: PanelState.Event) {
        state.handle(event)
        panel.setShown(state.appearance != .hidden)

        if !state.isWaitingForHold {
            holdTimer?.cancel()
            holdTimer = nil
        } else if holdTimer == nil {
            holdTimer = Task {
                try? await Task.sleep(for: Self.holdDelay)
                if !Task.isCancelled { handle(.heldLongEnough) }
            }
        }
    }
}
