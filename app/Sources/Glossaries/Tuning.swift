import SwiftUI

/// How the panel feels: how big it is, when it turns into a ghost, how see-through a ghost is, and how it comes and goes.
/// Change a number, build and look.
enum Tuning {
    // MARK: How big and where, in points. This is how it starts; the size and place you give it win.

    static let size = CGSize(width: 700, height: 322)
    /// From the top and the right of the screen.
    static let margin = 20.0
    /// The width of one term with its explanation. The panel shows as many next to each other as fit.
    static let block = 240.0
    /// Between two blocks, sideways and down.
    static let gap = CGSize(width: 28, height: 16)
    /// Between the blocks and the edge of the panel.
    static let edge = 24.0
    /// The smallest you can make it: one column and three rows.
    static let least = CGSize(width: block + 2 * edge, height: 260)
    /// How far inside the panel an edge can be held to resize it. A corner reaches twice as far.
    static let grab = 10.0
    /// For a message instead of a glossary. It sits in the same corner.
    static let messageSize = CGSize(width: 440, height: 270)

    // MARK: Switching to another glossary

    /// How many recent glossaries the row at the top keeps.
    static let recents = 8
    /// How far your fingers go, in points, to swipe to the next one. A short flick of half of it counts too.
    static let swipe = 60.0
    /// How much the terms move along with your fingers. 0 is not at all.
    static let give = 0.3
    /// How far the next glossary slides in, in points, and how long that takes, in seconds.
    static let slide = 32.0
    static let switching = 0.22

    // MARK: Search

    /// The most it shows. The best ones come first.
    static let results = 40
    /// How long a term you picked stays marked, in seconds, and how dark the mark is.
    static let marked = 1.6
    static let mark = 0.1

    // MARK: When files change, in seconds

    /// A file must stay the same for this long before the panel shows what is in it, so you never see half of one.
    static let settle = 1.0
    /// How long you keep seeing the good version of a file that someone emptied or broke.
    static let patience = 10.0

    /// How long the panel says it is ready after the app starts.
    static let greeting: Duration = .seconds(3)

    // MARK: When it turns into a ghost

    /// How far the mouse may move, in points, before it counts as moving.
    static let nudge = 40.0
    /// The mouse counts as still after this long. Small moves with a pause in between do not add up.
    static let rest: Duration = .milliseconds(250)

    // MARK: How it looks. 1 is fully there, 0 is gone.

    static let solid = Look(terms: 1, quiet: 1, frost: 0, shade: 0.6, glass: 1)
    static let ghost = Look(terms: 0.72, quiet: 0, frost: 1, shade: 0, glass: 0.2)
    /// Instead of both, when Reduce Transparency is on in System Settings.
    static let opaque = Look(terms: 1, quiet: 1, frost: 0, shade: 1, glass: 0)
    /// What it takes shape from, and dissolves into.
    static let hidden = Look(terms: 0, quiet: 0, frost: 0, shade: 0, glass: 0, mist: 1)

    /// The frosted glass behind each term in a ghost: how soft its edge is, and how far it reaches past the word, in points.
    static let frostEdge = 9.0
    static let frostReach = CGSize(width: 18, height: 12)
    /// The same for the names in the full list, which stand closer together.
    static let nameFrostReach = CGSize(width: 14, height: 9)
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
    /// Frosted glass right behind each term, so the text on the page behind it loses its shape.
    var frost: Double
    var shade: Double
    var glass: Double
    /// 1 is a shapeless cloud, 0 is sharp and in place.
    var mist = 0.0
}
