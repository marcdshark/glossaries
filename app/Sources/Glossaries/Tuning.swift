import SwiftUI

/// How the panel feels: how big it is, when it turns into a ghost, how see-through a ghost is, and how it comes and goes.
/// Change a number, build and look.
enum Tuning {
    // MARK: How big and where, in points. This is how it starts; the size and place you give it win.

    static let size = CGSize(width: 700, height: 380)
    /// From the top and the right of the screen.
    static let margin = 20.0
    /// The width of one term with its explanation. The panel shows as many next to each other as fit.
    static let block = 232.0
    /// The smallest you can make it: one column and a few rows.
    static let least = CGSize(width: block + 2 * edge, height: 260)
    /// How far inside the panel an edge can be held to resize it. A corner reaches twice as far.
    static let grab = 10.0
    /// For a message instead of a glossary. It sits in the same corner.
    static let messageSize = CGSize(width: 440, height: 290)

    // MARK: Room to breathe, in points. Little within a group and more between groups, so space alone shows what belongs together.

    /// Between what is in the panel and its edge. The icons, the terms, the areas, the results and × all line up with it.
    static let edge = 28.0
    /// Above the line at the top. At least as much as `grab`, or a click there would take the edge.
    static let aboveLine = 16.0
    /// Between the line at the top and what is below it.
    static let belowLine = 24.0
    /// In that line: between the two icons and the recent names, and between two names. A narrow panel has less room after the icons.
    static let afterIcons = 28.0
    static let betweenNames = 8.0
    /// Between a term and its explanation.
    static let explanation = 3.0
    /// Between two blocks, sideways and down. In the full list, also down between two areas.
    static let gap = CGSize(width: 36, height: 22)
    /// How high one result of search is.
    static let result = 32.0

    // MARK: Text size, which you choose in the settings

    /// Next to normal, which is 1. The blocks get as much wider or narrower.
    static let textSizes = (small: 0.88, large: 1.2, largest: 1.4)

    // MARK: Settings

    /// How often the open window looks whether you changed "Open at login" in System Settings.
    static let loginLook: Duration = .seconds(2)

    // MARK: Switching to another glossary

    /// How many recent glossaries the row at the top keeps.
    static let recents = 8
    /// How far your fingers go, in points, to swipe to the next one. A short flick of half of it counts too.
    static let swipe = 60.0
    /// How much the terms move along with your fingers. 0 is not at all.
    static let give = 0.3

    // MARK: Search

    /// The most it shows. The best ones come first.
    static let results = 40
    /// With less room than this for the explanation, in points, a result goes without it.
    static let leastExplanation = 80.0
    /// How long a term you picked stays marked, in seconds, and how dark the mark is.
    static let marked = 1.6
    static let mark = 0.1

    // MARK: When files change, in seconds

    /// A file must stay the same for this long before the panel shows what is in it, so you never see half of one.
    static let settle = 1.0
    /// How long you keep seeing the good version of a file that someone emptied or broke.
    static let patience = 10.0

    // MARK: Our glossaries

    /// How often the app asks whether there are new ones, in seconds: once a day.
    static let check = 24.0 * 60 * 60
    /// How often it looks whether that is due. After a check that failed, this is also when it tries again.
    static let look: Duration = .seconds(60 * 60)
    /// How long it waits when nothing arrives, and for the whole download, in seconds. Then it says so.
    static let quiet = 15.0
    static let whole = 60.0

    // MARK: Messages

    /// How long the setup waits for your key before it says what may be wrong.
    static let keyHelp: Duration = .seconds(8)
    /// How long you must see your glossaries in the last step before the setup is done. A shorter press does not count.
    static let tried: Duration = .milliseconds(1200)
    /// How long the panel says it is ready after the app starts.
    static let greeting: Duration = .seconds(3)

    // MARK: When it turns into a ghost

    /// How far the mouse may move, in points, before it counts as moving.
    static let nudge = 40.0
    /// The mouse counts as still after this long. Small moves with a pause in between do not add up.
    static let rest: Duration = .milliseconds(250)

    // MARK: How it looks. 1 is fully there, 0 is gone.

    static let solid = Look(terms: 1, quiet: 1, frost: 0, shade: 0.6, glass: 1)
    /// In dark mode it lets a little less of a white page through. Otherwise quiet words would have to be nearly white to be readable.
    static let solidDark = Look(terms: 1, quiet: 1, frost: 0, shade: 0.8, glass: 1)
    static let ghost = Look(terms: 0.72, quiet: 0, frost: 1, shade: 0, glass: 0.2)
    /// Instead of both, when Reduce Transparency is on in System Settings.
    static let opaque = Look(terms: 1, quiet: 1, frost: 0, shade: 1, glass: 0)
    /// What it takes shape from, and dissolves into.
    static let hidden = Look(terms: 1, quiet: 0, frost: 0, shade: 0, glass: 0, mist: 1)

    /// The frosted glass behind each term in a ghost: how soft its edge is, and how far it reaches past the word, in points.
    static let frostEdge = 9.0
    static let frostReach = CGSize(width: 18, height: 12)
    /// The same for the names in the full list, which stand closer together.
    static let nameFrostReach = CGSize(width: 14, height: 9)

    /// Quiet words, such as explanations. With this they have a contrast of at least 4.5 to 1 with the glass, over a white page and over dark code.
    static let grey = 0.78
    /// The same in dark mode on a marked row and in the search field, because those are lighter and so closer to the words.
    static let greyOnDarkMark = 0.97

    // MARK: How everything moves: it takes shape out of a soft blur, and dissolves back into it

    /// The whole panel.
    static let panel = Motion(blur: 12, drift: 14, words: 0.12, shape: 0.35, leave: 0.4)
    /// Everything that changes inside it: the same motion, half as far and quicker.
    static let part = Motion(blur: 6, drift: 7, words: 0.12, shape: 0.18, leave: 0.16)
    /// The edge of the glass is as soft as this while it has no shape, in points.
    static let softEdge = 70.0
    /// How long the panel takes to turn into a ghost, in seconds.
    static let turnGhost = 0.45
}

/// How something comes and goes. Distances in points, times in seconds.
struct Motion {
    /// How far away it starts, and ends: this blurred and this much out of place.
    let blur: Double
    let drift: Double
    /// Words come first, so you can read them almost at once. What is around them takes shape after that.
    let words: Double
    let shape: Double
    let leave: Double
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
