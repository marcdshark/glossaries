import CoreGraphics

/// Decides where the panel goes and how big it is. Remembered by its top right corner, so it stays put when its size changes.
public enum PanelPlace {
    /// - Parameters:
    ///   - size: the size it starts with.
    ///   - share: the most of the screen's width it may take at first, from 0 to 1.
    ///   - own: the size you gave it yourself. It wins from the starting size, as long as it fits the screen.
    ///   - least: smaller is of no use.
    ///   - corner: where you left it, or nil to start on the right of the current screen.
    ///   - screens: the usable part of every screen that is connected now.
    public static func frame(
        size: CGSize, share: CGFloat = 1, own: CGSize? = nil, least: CGSize = .zero,
        corner: CGPoint?, screens: [CGRect], current: CGRect, margin: CGFloat
    ) -> CGRect {
        func frame(on screen: CGRect) -> CGRect {
            let wanted = own ?? CGSize(
                width: min(size.width, screen.width * share, screen.width - 2 * margin),
                height: min(size.height, screen.height - 2 * margin))
            let width = min(max(wanted.width, least.width), screen.width)
            let height = min(max(wanted.height, least.height), screen.height)
            let corner = corner ?? CGPoint(x: screen.maxX - margin, y: screen.midY + height / 2)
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

    /// Your own size after you dragged an edge. A side you left alone keeps what it was, also when this screen is too small for it.
    public static func own(after old: CGSize, to new: CGSize, before own: CGSize?) -> CGSize? {
        if new == old { return own }
        let own = own ?? new
        return CGSize(
            width: new.width == old.width ? own.width : new.width,
            height: new.height == old.height ? own.height : new.height)
    }
}
