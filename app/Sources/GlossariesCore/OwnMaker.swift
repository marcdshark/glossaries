import Foundation

/// Making your own glossaries with your agent: what the panel says around it, and what to expect after you copied the message.
public struct OwnMaker: Sendable {
    public enum Step: Hashable, Sendable {
        /// For someone who has glossaries. Without any, the first click already copies.
        case offer
        /// The number goes up with every copy, so a second one shows too.
        case copied(Int)
        /// You closed the panel after copying, and there is no glossary yet.
        case waiting
        /// Your agent saved something that is no glossary.
        case strays
        /// You chose another folder, and the message you copied names the old one.
        case moved
        /// There was no place for a new folder.
        case failed
    }

    /// Nil when the panel is about something else.
    public private(set) var step: Step?

    /// Where your agent saves them, until you copy the message again or choose another folder. Does not depend on what the panel says.
    private var folder: URL?
    /// Your agent made something since you copied the message. More may follow, but only the first opens by itself.
    public private(set) var hasArrived = false
    /// What was in there when you copied the message, and what came since. Nil for one of which only the id is known.
    private var seen: [String: Glossary?] = [:]
    private var hadStrays = false
    private var copies = 0
    /// The panel closed since. What it says stays until it opens again, because it is still dissolving.
    private var isClosed = false

    public init() {}

    public mutating func offer() { (step, isClosed) = (.offer, false) }
    public mutating func fail() { (step, isClosed) = (.failed, false) }

    public mutating func copied(for folder: URL, _ library: Library) {
        copies += 1
        (step, isClosed, self.folder, hadStrays, hasArrived) = (.copied(copies), false, folder, library.hasStrays, false)
        seen = Dictionary(library.glossaries.map { ($0.id, $0) }) { first, _ in first }
    }

    /// The app was quit after you copied the message, and your agent still has it.
    /// - Parameter had: the ids of what was in the folder when you copied it.
    public mutating func goOn(in folder: URL, had: [String], hasArrived: Bool) {
        (self.folder, self.hasArrived) = (folder, hasArrived)
        seen = Dictionary(had.map { ($0, nil) }) { first, _ in first }
    }

    /// Only takes the message off the screen. Your agent still has it, unless it names the wrong folder.
    public mutating func end() {
        if step == .moved { folder = nil }
        step = nil
    }

    public mutating func closed() { isClosed = true }

    /// - Parameter isFree: there is nothing to do first.
    public mutating func opened(_ library: Library, isFree: Bool) {
        guard isClosed else { return }
        end()
        if folder != nil, !hasArrived, isFree, library.folder == .found, library.glossaries.isEmpty { step = library.hasStrays && !hadStrays ? .strays : .waiting }
    }

    /// The panel shows this folder now.
    public mutating func follow(_ new: URL) {
        step = nil
        guard let folder, folder.path != new.path else { return }
        // Once something arrived, the message did its work.
        if hasArrived { self.folder = nil } else { (step, isClosed) = (.moved, false) }
    }

    /// The files changed.
    /// - Parameter known: the ids of the ones that the app wrote itself, or that only got another name.
    /// - Returns: what your agent made, each one once. A better version of one you had only counts as the first, because later on it may be you who changed it.
    public mutating func changed(to library: Library, except known: Set<String>) -> [Glossary] {
        guard folder != nil, step != .moved else { return [] }
        // Makes way for what is wrong with the folder. What comes back with it is not new.
        guard library.folder == .found else { step = nil; return [] }
        for one in library.glossaries where known.contains(one.id) { seen[one.id] = one }
        let made = library.glossaries.filter { one in
            guard let old = seen[one.id] else { return true }
            return !hasArrived && old != nil && old != one
        }
        for one in made { seen[one.id] = one }
        if !made.isEmpty {
            // What you were doing when a later one arrives goes on.
            if !hasArrived { step = nil }
            hasArrived = true
        } else if step == .strays, !library.hasStrays {
            step = .waiting
        } else if library.hasStrays, !hadStrays, step != nil, step != .offer {
            step = .strays
        }
        return made
    }
}
