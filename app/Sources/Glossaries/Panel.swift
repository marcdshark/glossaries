import AppKit
import GlossariesCore
import SwiftUI

/// The floating window. It never becomes key, so the keyboard stays with the app you are in.
final class Panel: NSPanel {
    private static let margin: CGFloat = 16

    private let model: AppModel
    private var size = Tuning.size
    private var isShown = false
    private var removal: Task<Void, Never>?
    /// Where you hold the panel while you drag it, seen from its bottom left corner.
    private var grip: CGPoint?

    /// The top right corner where you left it. Nil until you drag it for the first time.
    private var corner: CGPoint? {
        get { UserDefaults.standard.string(forKey: "corner").map(NSPointFromString) }
        set { UserDefaults.standard.set(newValue.map(NSStringFromPoint), forKey: "corner") }
    }

    init(model: AppModel) {
        self.model = model
        super.init(
            contentRect: NSRect(origin: .zero, size: Tuning.size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        // The window's own shadow would draw a hard line around the soft edge.
        hasShadow = false
        animationBehavior = .none
        contentView = FirstClickView(rootView: PanelView(model: model, onDrag: { [weak self] in self?.drag(isDone: $0) }))
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Only the window. The view itself takes shape and dissolves.
    func setShown(_ shown: Bool) {
        let newSize = model.isMessage ? Tuning.messageSize : Tuning.size
        if shown, !isVisible || newSize != size {
            if grip != nil { endDrag() }
            size = newSize
            putInPlace()
        }
        guard shown != isShown else { return }
        isShown = shown
        // While it dissolves, clicks already go to what is behind it.
        ignoresMouseEvents = !shown
        removal?.cancel()
        if shown {
            orderFrontRegardless()
        } else {
            if grip != nil { endDrag() }
            removal = Task {
                try? await Task.sleep(for: .seconds(Tuning.dissolve * 1.5))
                if !Task.isCancelled { orderOut(nil) }
            }
        }
    }

    private func putInPlace() {
        guard let current = NSScreen.main?.visibleFrame else { return }
        setFrame(
            PanelPlace.frame(
                size: size, share: Tuning.share, corner: corner, screens: NSScreen.screens.map(\.visibleFrame),
                current: current, margin: Self.margin),
            display: true)
        // Takes its new size at once. Otherwise the view would grow into it while it takes shape.
        contentView?.layoutSubtreeIfNeeded()
    }

    @objc private func screensChanged() {
        if isShown { putInPlace() }
    }

    /// Follows the mouse itself, because the gesture's coordinates move along with the window.
    private func drag(isDone: Bool) {
        // Closed while you were still holding it.
        guard isShown else { return }
        let mouse = NSEvent.mouseLocation
        let grip = grip ?? CGPoint(x: mouse.x - frame.minX, y: mouse.y - frame.minY)
        self.grip = grip
        setFrameOrigin(CGPoint(x: mouse.x - grip.x, y: mouse.y - grip.y))
        if isDone { endDrag() }
    }

    private func endDrag() {
        grip = nil
        corner = CGPoint(x: frame.maxX, y: frame.maxY)
    }
}

/// Lets the first click on the panel do its work, since the panel is never the active window.
private final class FirstClickView: NSHostingView<PanelView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
