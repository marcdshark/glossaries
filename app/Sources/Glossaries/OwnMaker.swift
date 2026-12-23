import AppKit
import GlossariesCore
import Observation

/// Making your own glossaries with your agent: copies the message, and knows what the panel says around it.
@MainActor
@Observable
final class OwnMaker {
    enum Step: Hashable {
        /// For someone who has glossaries. Without any, the first click already copies.
        case offer
        /// The number goes up with every copy, so a second one shows too.
        case copied(Int)
        /// You closed the panel after copying, and there is no glossary yet.
        case waiting
        /// There was no place for a new folder.
        case failed
    }

    /// Nil when the panel is about something else.
    private(set) var step: Step?
    /// The next glossary that is new or changed is probably the one your agent made.
    var expects: Bool { if case .copied = step { true } else { step == .waiting } }

    @ObservationIgnored private var copies = 0
    /// The panel closed since. What it says stays until it opens again, because it is still dissolving.
    @ObservationIgnored private var isClosed = false

    func offer() { (step, isClosed) = (.offer, false) }
    func end() { step = nil }
    func closed() { isClosed = true }

    /// - Parameter isWaiting: there is nothing else to show or to do first.
    func opened(isWaiting: Bool) {
        guard isClosed else { return }
        step = expects && isWaiting ? .waiting : nil
    }

    func fail() { (step, isClosed) = (.failed, false) }

    func copy(for folder: URL) {
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(AgentMessage.text(for: folder), forType: .string) else { return }
        copies += 1
        (step, isClosed) = (.copied(copies), false)
    }
}
