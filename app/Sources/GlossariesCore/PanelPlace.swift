import CoreGraphics

/// Decides where the panel goes and how big it is. Remembered by its top right corner, so it stays put when its size changes.
public enum PanelPlace {
    /// - Parameters:
    ///   - size: the size it starts with.
    ///   - own: the size you gave it yourself. It wins from the starting size, as long as it fits the screen.
    ///   - least: smaller is of no use.
    ///   - corner: where you left it, or nil to start at the top right of the current screen.
    ///   - screens: the usable part of every screen that is connected now.
    public static func frame(
        size: CGSize, own: OwnSize = OwnSize(), least: CGSize = .zero,
        corner: CGPoint?, screens: [CGRect], current: CGRect, margin: CGFloat
    ) -> CGRect {
        func frame(on screen: CGRect) -> CGRect {
            let wantedWidth = own.width ?? min(size.width, screen.width - 2 * margin)
            let wantedHeight = own.height ?? min(size.height, screen.height - 2 * margin)
            let width = min(max(wantedWidth, least.width), screen.width)
            let height = min(max(wantedHeight, least.height), screen.height)
            let corner = corner ?? CGPoint(x: screen.maxX - margin, y: screen.maxY - margin)
            return CGRect(x: corner.x - width, y: corner.y - height, width: width, height: height)
        }
        func shared(_ screen: CGRect) -> CGFloat {
            let part = screen.intersection(frame(on: screen))
            return part.width * part.height
        }

        let best = screens.max { shared($0) < shared($1) }
        let screen = corner != nil && best.map(shared) ?? 0 > 0 ? best! : current
        var frame = frame(on: screen)
        frame.origin.x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, screen.minY), screen.maxY - frame.height)
        return frame
    }

    /// Moves a window sideways when it would share its place with the panel. Without enough room it covers as little as it can.
    public static func beside(_ panel: CGRect, _ window: CGRect, on screen: CGRect, gap: CGFloat) -> CGRect {
        guard window.intersects(panel) else { return window }
        let isLeft = panel.minX - screen.minX > screen.maxX - panel.maxX
        var window = window
        window.origin.x = isLeft
            ? max(panel.minX - gap - window.width, screen.minX)
            : min(panel.maxX + gap, screen.maxX - window.width)
        return window
    }
}

/// The size you gave the panel yourself. A side is nil until you drag it.
public struct OwnSize: Equatable, Sendable {
    public var width: CGFloat?
    public var height: CGFloat?

    public init(width: CGFloat? = nil, height: CGFloat? = nil) {
        self.width = width
        self.height = height
    }

    /// A side you left alone keeps what it was, also when this screen is too small for it.
    public mutating func remember(from old: CGSize, to new: CGSize) {
        if new.width != old.width { width = new.width }
        if new.height != old.height { height = new.height }
    }
}
