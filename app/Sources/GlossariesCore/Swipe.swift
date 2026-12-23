/// Tells a sideways swipe from scrolling up and down. The first few points decide, and that holds until the fingers leave.
public struct Swipe: Sendable {
    public enum Phase: Sendable { case began, changed, ended, momentum }

    public enum Answer: Equatable, Sendable {
        /// Too little movement to tell.
        case wait
        case scroll
        /// How far sideways so far. 0 means let go too early.
        case pull(Double)
        /// 1 is the next glossary, -1 the previous one.
        case step(Int)
        /// The rest of a swipe that already did its work.
        case nothing
    }

    private enum Kind { case unknown, scroll, sideways, done }

    /// How far the fingers go for one step. After half of it, letting go is enough.
    private let distance: Double
    private var kind = Kind.done
    private var moved = (x: 0.0, y: 0.0)

    public init(distance: Double) { self.distance = distance }

    public mutating func handle(_ phase: Phase, x: Double, y: Double) -> Answer {
        if phase == .began { (kind, moved) = (.unknown, (0, 0)) }
        if phase != .momentum { moved = (moved.x + x, moved.y + y) }

        if kind == .unknown, max(abs(moved.x), abs(moved.y)) >= 4 {
            kind = abs(moved.x) > 2 * abs(moved.y) ? .sideways : .scroll
        }
        if kind == .scroll { return .scroll }
        let isOver = phase == .ended || phase == .momentum
        if kind == .sideways, abs(moved.x) >= (isOver ? distance / 2 : distance) {
            kind = .done
            return .step(moved.x < 0 ? 1 : -1)
        }
        defer { if isOver { kind = .done } }
        return switch kind {
        case .unknown: isOver ? .nothing : .wait
        case .sideways: .pull(isOver ? 0 : moved.x)
        default: .nothing
        }
    }
}
