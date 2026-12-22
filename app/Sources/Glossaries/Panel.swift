import AppKit
import SwiftUI

/// The floating window. It never becomes key, so the keyboard stays with the app you are in.
final class Panel: NSPanel {
    private static let size = NSSize(width: 480, height: 760)
    private static let margin: CGFloat = 16
    private static let fade: TimeInterval = 0.15

    private var isShown = false

    init(model: AppModel) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        alphaValue = 0
        contentView = FirstClickView(rootView: PanelView(model: model))
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func setShown(_ shown: Bool) {
        guard shown != isShown else { return }
        isShown = shown
        if shown {
            moveToRightSide()
            orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fade
            animator().alphaValue = shown ? 1 : 0
        } completionHandler: {
            MainActor.assumeIsolated {
                if !self.isShown { self.orderOut(nil) }
            }
        }
    }

    private func moveToRightSide() {
        guard let area = NSScreen.main?.visibleFrame else { return }
        let height = min(Self.size.height, area.height - 2 * Self.margin)
        setFrame(
            NSRect(x: area.maxX - Self.size.width - Self.margin, y: area.midY - height / 2,
                   width: Self.size.width, height: height),
            display: true)
    }
}

/// Lets the first click on the panel do its work, since the panel is never the active window.
private final class FirstClickView: NSHostingView<PanelView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
