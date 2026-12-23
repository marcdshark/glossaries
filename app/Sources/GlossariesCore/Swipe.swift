/// Tells a sideways swipe from scrolling up and down. Scrolling holds until the fingers leave; a swipe can still turn into scrolling.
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

        let sideways = abs(moved.x), upright = abs(moved.y)
        if kind == .unknown, max(sideways, upright) >= 4 {
            // A shaky start is not clear yet, so it gets a little longer.
            if sideways > 2 * upright { kind = .sideways }
            else if upright > 2 * sideways { kind = .scroll }
            else if max(sideways, upright) >= 10 { kind = sideways > 1.5 * upright ? .sideways : .scroll }
        }
        if kind == .sideways, upright >= sideways { kind = .scroll }
        if kind == .scroll { return .scroll }
        let isOver = phase == .ended || phase == .momentum
        if kind == .sideways, sideways >= (isOver ? distance / 2 : distance) {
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
