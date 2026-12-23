import AppKit
import GlossariesCore

/// The only window that takes the keyboard: just the text you type in search, lying over the panel's top line.
/// It does not make the app active, so your own app stays in front and its windows stay where they are.
/// A window gives the keyboard back by closing. That is why this is not part of the panel, which stays open.
final class SearchField: NSPanel, NSTextFieldDelegate {
    /// How far a text field keeps its text from the side.
    static let inset = 2.0
    private let model: AppModel
    private let field = NSTextField()
    /// The Return or Esc you still hold, and what it does once you let go.
    private var held: (key: UInt16, act: @MainActor () -> Void)?

    init(model: AppModel) {
        self.model = model
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        animationBehavior = .none
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.setAccessibilityLabel(Words.search)
        field.delegate = self
        contentView = field
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    override var canBecomeKey: Bool { true }

    func open(on panel: Panel) {
        field.stringValue = ""
        level = panel.level
        collectionBehavior = panel.collectionBehavior
        putInPlace(on: panel)
        // Moves along when you drag the panel.
        panel.addChildWindow(self, ordered: .above)
        makeKeyAndOrderFront(nil)
        makeFirstResponder(field)
        // Off: replacing text, correcting spelling, smart quotes and dashes. What you type is what it looks for.
        (field.currentEditor() as? NSTextView)?.enabledTextCheckingTypes = 0
        // The cursor shows as the names below it leave. It takes what you type from the start.
        alphaValue = 0
        NSAnimationContext.runAnimationGroup {
            $0.duration = Tuning.part.words
            $0.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }
    }

    /// The keyboard goes back to the app you were in, because the panel itself cannot take it.
    override func close() {
        held = nil
        orderOut(nil)
    }

    func putInPlace(on panel: Panel) {
        let line = TopLine.field(in: panel.frame), height = field.intrinsicContentSize.height
        setFrame(CGRect(x: line.minX, y: line.midY - height / 2, width: line.width, height: height), display: true)
    }

    /// Something else has the keyboard now, for example after you clicked in another app.
    override func resignKey() {
        super.resignKey()
        model.endSearch()
    }

    /// Another Space can have the same app in front, and then macOS may leave the keyboard here.
    @objc private func spaceChanged() { model.endSearch() }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyUp where event.keyCode == held?.key:
            let act = held?.act
            held = nil
            act?()
        // No menu: choosing something from it is a click outside the panel, which closes search first.
        case .rightMouseDown: break
        case .leftMouseDown where event.modifierFlags.contains(.control): break
        default: super.sendEvent(event)
        }
    }

    func controlTextDidChange(_ notification: Notification) { model.query = field.stringValue }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(moveUp): model.select(-1)
        case #selector(moveDown): model.select(1)
        case #selector(insertNewline):
            if let match = model.selectedResult { whenKeyIsUp { [model] in model.pick(match) } }
        case #selector(cancelOperation): whenKeyIsUp { [model] in model.endSearch() }
        case #selector(insertTab), #selector(insertBacktab): break
        default: return false
        }
        return true
    }

    /// A key you hold a little long repeats, and then Return would send your half-finished message in the app you go back to.
    /// If macOS never tells that you let go, the next Return or Esc works, and so does every other way to close search.
    private func whenKeyIsUp(_ act: @escaping @MainActor () -> Void) {
        // With Command held, macOS does not tell when a key is let go.
        guard let event = NSApp.currentEvent, event.type == .keyDown, !event.modifierFlags.contains(.command) else { return act() }
        held = (event.keyCode, act)
    }
}
