import AppKit
import GlossariesCore
import SwiftUI

/// The floating window. It never becomes key, so the keyboard stays with the app you are in. Only its search field takes it.
final class Panel: NSPanel {
    private let model: AppModel
    private var isMessage = false
    private var isShown = false
    private var removal: Task<Void, Never>?
    /// Makes the window as small as what it shows, once the other panel in it has dissolved.
    private var trim: (task: Task<Void, Never>, frame: CGRect)?
    /// Where you hold the panel while you drag it, seen from its bottom left corner.
    private var grip: CGPoint?
    /// The edge you hold to resize the panel, with the frame and the mouse as they were when you took it.
    private var held: (edge: PanelEdge, frame: CGRect, mouse: CGPoint)?

    private lazy var search = SearchField(model: model)
    private lazy var keyField = KeyField { [model] in model.keys.lostKeyboard() }

    private var swipe = Swipe(distance: Tuning.swipe)
    /// The start of a gesture that may still turn out to be scrolling.
    private var waiting: NSEvent?
    /// The gesture began on the row of names, so it moves the row.
    private var isOnRow = false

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
        // Command+H in search would hide it for good.
        canHide = false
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
            forgetSwipe()
            let makesWay = isVisible && isMessage != model.isMessage
            isMessage = model.isMessage
            putInPlace(with: makesWay ? frame : nil)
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
            forgetSwipe()
            removal = Task {
                try? await Task.sleep(for: Self.untilGone)
                if !Task.isCancelled { orderOut(nil) }
            }
        }
    }

    static let untilGone = Duration.seconds(Tuning.panel.leave * 1.5)

    func setSearching(_ searching: Bool) {
        guard searching else { return search.close() }
        forgetSwipe()
        search.open(on: self)
    }

    /// Only for a panel you see.
    func setChoosingKey(_ choosing: Bool) { if choosing, isShown { keyField.open(on: self) } else { keyField.close() } }
    var isChoosingKey: Bool { keyField.isVisible }

    func place(isMessage: Bool) -> CGRect? {
        guard let current = NSScreen.main?.visibleFrame else { return nil }
        let screens = NSScreen.screens.map(\.visibleFrame)
        return isMessage
            ? PanelPlace.frame(size: Tuning.messageSize, corner: corner, screens: screens, current: current, margin: Tuning.margin)
            : PanelPlace.frame(
                size: Tuning.size, own: model.ownSize, least: Tuning.least,
                corner: corner, screens: screens, current: current, margin: Tuning.margin)
    }

    /// With room for what makes way, for as long as that dissolves.
    private func putInPlace(with leaving: CGRect? = nil) {
        guard let place = place(isMessage: isMessage) else { return }
        trim?.task.cancel()
        trim = nil
        let both = leaving.map(place.union) ?? place
        if both != place {
            let task = Task {
                try? await Task.sleep(for: Self.untilGone)
                if !Task.isCancelled { trimNow() }
            }
            trim = (task, place)
        }
        fill(both, with: place.size)
    }

    private func trimNow() {
        guard let trim else { return }
        trim.task.cancel()
        self.trim = nil
        fill(trim.frame, with: trim.frame.size)
    }

    private func fill(_ window: CGRect, with place: CGSize) {
        model.room = isMessage || window.size == place ? nil : place
        setFrame(window, display: true)
        search.putInPlace(on: self)
        // Takes its new size at once. Otherwise the view would grow into it while it takes shape.
        contentView?.layoutSubtreeIfNeeded()
    }

    /// After the screens or your own size changed.
    @objc func updateSize() {
        letGoOfEdge()
        trimNow()
        if isShown { putInPlace() }
    }

    /// Edges and corners resize. macOS's own resizing only reacts to a hairline, and not while another app is active.
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown where trim != nil:
            let mouse = convertPoint(toScreen: event.locationInWindow)
            trimNow()
            // The window just got smaller, so the same place on the screen is somewhere else in it.
            sendEvent(event.moved(to: convertPoint(fromScreen: mouse)))
        case .leftMouseDown where takeEdge(at: convertPoint(toScreen: event.locationInWindow)): break
        case .leftMouseDragged where held != nil: resize()
        case .leftMouseUp where held != nil: letGoOfEdge()
        case .scrollWheel where isSwipe(event): break
        default: super.sendEvent(event)
        }
    }

    /// A swipe never reaches the scroll view, and scrolling reaches it from its start. So the two cannot fight.
    private func isSwipe(_ event: NSEvent) -> Bool {
        // Fingers that only rest on the trackpad.
        if event.phase == .mayBegin { return true }
        guard isShown, !isMessage, !model.isSearching else { return false }
        guard let phase = Swipe.Phase(event) else { return isRowWheeled(event) }
        if phase == .began {
            waiting = nil
            isOnRow = longRow(under: event) != nil
        }
        if isOnRow { return false }
        let answer = swipe.handle(phase, x: event.scrollingDeltaX, y: event.scrollingDeltaY)
        model.swiped(answer)
        if answer == .scroll {
            if let waiting { super.sendEvent(waiting) }
            waiting = nil
            return false
        }
        // A scroll view that sees a gesture begin sideways would not scroll up and down after that. It can do without.
        if phase == .began, abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) { waiting = event }
        return true
    }

    /// A mouse wheel only goes up and down, so over a long row it moves the row.
    private func isRowWheeled(_ event: NSEvent) -> Bool {
        guard event.scrollingDeltaX == 0, let row = longRow(under: event) else { return false }
        let clip = row.contentView
        let step = event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : row.horizontalLineScroll)
        clip.scroll(to: clip.constrainBoundsRect(clip.bounds.offsetBy(dx: -step, dy: 0)).origin)
        row.reflectScrolledClipView(clip)
        return true
    }

    /// The row of names, when the mouse is over it and there are more names than fit.
    private func longRow(under event: NSEvent) -> NSScrollView? {
        let view = contentView?.hitTest(event.locationInWindow)
        guard let row = view as? NSScrollView ?? view?.enclosingScrollView, let names = row.documentView,
              names.frame.width + row.contentInsets.left + row.contentInsets.right > row.frame.width + 1 else { return nil }
        return row
    }

    /// The rest of a gesture does nothing once the panel closed, searches or shows something else.
    private func forgetSwipe() {
        swipe = Swipe(distance: Tuning.swipe)
        waiting = nil
        isOnRow = false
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
        search.putInPlace(on: self)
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

extension NSEvent {
    /// The same press of the mouse, somewhere else in the window.
    fileprivate func moved(to place: CGPoint) -> NSEvent {
        NSEvent.mouseEvent(
            with: type, location: place, modifierFlags: modifierFlags, timestamp: timestamp, windowNumber: windowNumber,
            context: nil, eventNumber: eventNumber, clickCount: clickCount, pressure: pressure) ?? self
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
