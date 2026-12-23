import AppKit
import GlossariesCore
import SwiftUI

/// The floating window. It never becomes key, so the keyboard stays with the app you are in.
final class Panel: NSPanel {
    private let model: AppModel
    private var isMessage = false
    private var isShown = false
    private var removal: Task<Void, Never>?
    /// Where you hold the panel while you drag it, seen from its bottom left corner.
    private var grip: CGPoint?
    /// The edge you hold to resize the panel, with the frame and the mouse as they were when you took it.
    private var held: (edge: PanelEdge, frame: CGRect, mouse: CGPoint)?

    private var swipe = Swipe(distance: Tuning.swipe)
    /// The start of a gesture that may still turn out to be a swipe.
    private var waiting: NSEvent?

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
        let view = FirstClickView(rootView: PanelView(model: model, onDrag: { [weak self] in self?.drag(isDone: $0) }))
        // The panel decides its own size limits.
        view.sizingOptions = []
        contentView = view
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateSize), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Only the window. The view itself takes shape and dissolves.
    func setShown(_ shown: Bool) {
        if shown, !isVisible || model.isMessage != isMessage {
            if grip != nil { endDrag() }
            letGoOfEdge()
            isMessage = model.isMessage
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
            letGoOfEdge()
            removal = Task {
                try? await Task.sleep(for: .seconds(Tuning.dissolve * 1.5))
                if !Task.isCancelled { orderOut(nil) }
            }
        }
    }

    private func putInPlace() {
        guard let current = NSScreen.main?.visibleFrame else { return }
        let screens = NSScreen.screens.map(\.visibleFrame)
        let place = isMessage
            ? PanelPlace.frame(size: Tuning.messageSize, corner: corner, screens: screens, current: current, margin: Tuning.margin)
            : PanelPlace.frame(
                size: Tuning.size, own: model.ownSize, least: Tuning.least,
                corner: corner, screens: screens, current: current, margin: Tuning.margin)
        setFrame(place, display: true)
        // Takes its new size at once. Otherwise the view would grow into it while it takes shape.
        contentView?.layoutSubtreeIfNeeded()
    }

    /// After the screens or your own size changed.
    @objc func updateSize() {
        letGoOfEdge()
        if isShown { putInPlace() }
    }

    /// Edges and corners resize. macOS's own resizing only reacts to a hairline, and not while another app is active.
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown where takeEdge(at: convertPoint(toScreen: event.locationInWindow)): break
        case .leftMouseDragged where held != nil: resize()
        case .leftMouseUp where held != nil: letGoOfEdge()
        case .scrollWheel where isSwipe(event): break
        default: super.sendEvent(event)
        }
    }

    /// A swipe never reaches the scroll view, not even its first points. So the two cannot fight.
    private func isSwipe(_ event: NSEvent) -> Bool {
        // Fingers that only rest on the trackpad.
        if event.phase == .mayBegin { return true }
        guard isShown, !isMessage, let phase = Swipe.Phase(event) else { return false }
        let answer = swipe.handle(phase, x: event.scrollingDeltaX, y: event.scrollingDeltaY)
        if answer == .scroll {
            if let waiting { super.sendEvent(waiting) }
            waiting = nil
            return false
        }
        waiting = phase == .began ? event : answer == .wait ? waiting : nil
        model.swiped(answer)
        return true
    }

    private func takeEdge(at mouse: CGPoint) -> Bool {
        guard isShown, !isMessage, let edge = PanelEdge(at: mouse, of: frame, reach: Tuning.grab) else { return false }
        held = (edge, frame, mouse)
        model.resizeBegan(at: edge)
        return true
    }

    private func resize() {
        guard let held, let screen = screen?.visibleFrame else { return }
        let mouse = NSEvent.mouseLocation
        let move = CGVector(dx: mouse.x - held.mouse.x, dy: mouse.y - held.mouse.y)
        setFrame(held.edge.resized(held.frame, by: move, least: Tuning.least, screen: screen), display: true)
        showPointer(for: held.edge)
    }

    private func letGoOfEdge() {
        guard let held else { return }
        self.held = nil
        if frame.size != held.frame.size { corner = CGPoint(x: frame.maxX, y: frame.maxY) }
        model.resizeEnded(from: held.frame.size, to: frame.size)
    }

    /// macOS may ignore this while another app is active, so the panel also lights up the edge itself.
    func showPointer(for edge: PanelEdge?) {
        guard let edge else { return NSCursor.arrow.set() }
        guard #available(macOS 15, *) else {
            // There is no public diagonal pointer before macOS 15.
            if edge.isSubset(of: [.left, .right]) { NSCursor.resizeLeftRight.set() }
            if edge.isSubset(of: [.top, .bottom]) { NSCursor.resizeUpDown.set() }
            return
        }
        let position: NSCursor.FrameResizePosition = switch edge {
        case .left: .left
        case .right: .right
        case .top: .top
        case .bottom: .bottom
        case [.left, .top]: .topLeft
        case [.right, .top]: .topRight
        case [.left, .bottom]: .bottomLeft
        default: .bottomRight
        }
        NSCursor.frameResize(position: position, directions: .all).set()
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

extension Swipe.Phase {
    /// Nil for a mouse with a wheel, which can only scroll.
    fileprivate init?(_ event: NSEvent) {
        if !event.momentumPhase.isEmpty { self = .momentum; return }
        switch event.phase {
        case .began: self = .began
        case .changed, .stationary: self = .changed
        case .ended, .cancelled: self = .ended
        default: return nil
        }
    }
}

/// Lets the first click on the panel do its work, since the panel is never the active window.
private final class FirstClickView: NSHostingView<PanelView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
