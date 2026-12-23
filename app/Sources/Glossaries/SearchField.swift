import AppKit
import GlossariesCore

/// The only window that takes the keyboard: just the text you type in search, lying over the panel's top line.
/// It does not make the app active, so your own app stays in front and its windows stay where they are.
/// A window gives the keyboard back by closing. That is why this is not part of the panel, which stays open.
final class SearchField: NSPanel, NSTextFieldDelegate {
    private let model: AppModel
    private let field = NSTextField()
    private var release: Task<Void, Never>?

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
        field.isAutomaticTextCompletionEnabled = false
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.placeholderString = Words.searchHint
        field.setAccessibilityLabel(Words.search)
        field.delegate = self
        contentView = field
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
        // Shows as the names below it leave. It takes what you type from the start.
        alphaValue = 0
        NSAnimationContext.runAnimationGroup {
            $0.duration = Tuning.switching
            $0.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 1
        }
    }

    /// The keyboard goes back to the app you were in, because the panel itself cannot take it.
    override func close() {
        release?.cancel()
        release = nil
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
    private func whenKeyIsUp(_ act: @escaping @MainActor () -> Void) {
        guard release == nil else { return }
        guard let event = NSApp.currentEvent, event.type == .keyDown else { return act() }
        let key = event.keyCode
        release = Task {
            while KeyListener.isDown(key), !Task.isCancelled { try? await Task.sleep(for: .milliseconds(5)) }
            if !Task.isCancelled { act() }
        }
    }
}
