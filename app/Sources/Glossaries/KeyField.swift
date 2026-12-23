import AppKit

/// Has the keyboard while the setup waits for your dictation key, because macOS only shows an app keys before you give the
/// permission when they are meant for it. You see nothing of this window, and your own app stays in front.
/// Like search, it is not part of the panel: a window gives the keyboard back by closing.
final class KeyField: NSPanel {
    private let onLost: () -> Void

    /// - Parameter onLost: you went on in another window.
    init(onLost: @escaping () -> Void) {
        self.onLost = onLost
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        animationBehavior = .none
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    override var canBecomeKey: Bool { true }

    func open(on panel: Panel) {
        level = panel.level
        collectionBehavior = panel.collectionBehavior
        setFrame(CGRect(x: panel.frame.midX, y: panel.frame.midY, width: 1, height: 1), display: false)
        panel.addChildWindow(self, ordered: .above)
        makeKeyAndOrderFront(nil)
    }

    override func close() { orderOut(nil) }

    override func resignKey() {
        super.resignKey()
        onLost()
    }

    /// Another Space can have the same app in front, and then macOS may leave the keyboard here.
    @objc private func spaceChanged() { if isVisible { onLost() } }
}
