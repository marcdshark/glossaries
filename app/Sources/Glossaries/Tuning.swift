import SwiftUI

/// How the panel feels: when it turns into a ghost, how see-through a ghost is, and how it comes and goes.
/// Change a number, build and look.
enum Tuning {
    // MARK: When it turns into a ghost

    /// How far the mouse may move, in points, before it counts as moving.
    static let nudge = 40.0
    /// The mouse counts as still after this long. Small moves with a pause in between do not add up.
    static let rest: Duration = .milliseconds(250)

    // MARK: How it looks. 1 is fully there, 0 is gone.

    static let solid = Look(terms: 1, quiet: 1, halo: 0, shade: 0.6, glass: 1)
    static let ghost = Look(terms: 0.72, quiet: 0.4, halo: 0.65, shade: 0, glass: 0.2)
    /// Instead of both, when Reduce Transparency is on in System Settings.
    static let opaque = Look(terms: 1, quiet: 1, halo: 0, shade: 1, glass: 0)
    /// What it takes shape from, and dissolves into.
    static let hidden = Look(terms: 0, quiet: 0, halo: 0, shade: 0, glass: 0, mist: 1)

    /// How soft the shade behind each term is, in points.
    static let haloBlur = 9.0
    /// The most a hidden panel is blurred, softened at the edge and lifted, in points.
    static let blur = 12.0
    static let softEdge = 70.0
    static let drift = 14.0

    // MARK: How fast, in seconds

    /// Solid, from nothing or from a ghost: the words come first, the glass takes shape around them.
    static let solidWords = 0.12
    static let solidGlass = 0.35
    static let turnGhost = 0.45
    static let dissolve = 0.4
}

struct Look: Equatable {
    var terms: Double
    /// Everything that is not a term: explanations and the glossary's name.
    var quiet: Double
    /// A soft shade right behind each term, so it can be read when the panel itself is almost gone.
    var halo: Double
    var shade: Double
    var glass: Double
    /// 1 is a shapeless cloud, 0 is sharp and in place.
    var mist = 0.0
}
