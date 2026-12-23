import CoreGraphics

/// The side of the panel you hold to resize it, or two sides for a corner.
public struct PanelEdge: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let left = PanelEdge(rawValue: 1)
    public static let right = PanelEdge(rawValue: 2)
    public static let top = PanelEdge(rawValue: 4)
    public static let bottom = PanelEdge(rawValue: 8)

    /// Nil when the point is not near an edge, or outside the frame.
    /// - Parameter reach: how far inside the frame an edge can be held. A corner reaches twice as far along its sides.
    public init?(at point: CGPoint, of frame: CGRect, reach: CGFloat) {
        let sides: [(PanelEdge, CGFloat)] = [
            (.left, point.x - frame.minX), (.right, frame.maxX - point.x),
            (.top, frame.maxY - point.y), (.bottom, point.y - frame.minY),
        ]
        guard let nearest = sides.map(\.1).min(), nearest >= 0, nearest <= reach else { return nil }
        self.init(sides.filter { $0.1 <= 2 * reach }.map(\.0))
    }

    /// The frame after moving the edge. It stops at the smallest size and at the screen; the other sides stay where they are.
    public func resized(_ frame: CGRect, by move: CGVector, least: CGSize, screen: CGRect) -> CGRect {
        var (minX, maxX, minY, maxY) = (frame.minX, frame.maxX, frame.minY, frame.maxY)
        // Where the edge already is always counts as allowed, so it never jumps.
        if contains(.left) { minX = min(max(minX + move.dx, min(screen.minX, minX)), max(maxX - least.width, minX)) }
        if contains(.right) { maxX = max(min(maxX + move.dx, max(screen.maxX, maxX)), min(minX + least.width, maxX)) }
        if contains(.bottom) { minY = min(max(minY + move.dy, min(screen.minY, minY)), max(maxY - least.height, minY)) }
        if contains(.top) { maxY = max(min(maxY + move.dy, max(screen.maxY, maxY)), min(minY + least.height, maxY)) }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
