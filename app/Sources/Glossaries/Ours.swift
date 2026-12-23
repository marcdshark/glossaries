import Foundation
import GlossariesCore
import Observation

/// Our glossaries in the panel: the first offer, the daily check, and what the note in the full list says.
@MainActor
@Observable
final class Ours {
    /// The first time, instead of a glossary.
    enum Offer: Equatable {
        case open
        case getting
        /// They are in the folder. The panel shows them in a moment.
        case arriving
        case failed(Trouble)
    }

    /// At the top of the full list.
    enum Note: Equatable {
        case news(News)
        case getting
        /// - Parameter left: the folder you chose before, if the app could not find it.
        case installed(Installed, left: URL?)
        case done(Outcome)
        case failed(Trouble)
    }

    private(set) var offer = Offer.open
    var isInstalling: Bool { offer == .getting || offer == .arriving }
    private(set) var note: Note?
    /// The app made this folder. For any other folder there is nothing to check or to get.
    private(set) var isOurs = false
    /// The ids of what it added and updated since the app started. So they do not count as made by your agent.
    private(set) var written: Set<String> = []

    /// The panel is open. Once you closed it on a failure, that makes way for the offer.
    var isOpen = false {
        didSet {
            guard oldValue, !isOpen, case .failed = offer else { return }
            let seen = offer
            whenOutOfSight { [self] in if !isOpen, offer == seen { offer = .open } }
        }
    }
    /// The full list is on the screen. What the note says changes when it is not, so nothing moves under your mouse.
    var isShown = false {
        didSet {
            if oldValue, !isShown { seen() }
        }
    }

    /// You saw what the note says. Once it is out of sight, it makes way for what is new.
    func seen() {
        let seen = note
        whenOutOfSight { [self] in
            guard !isShown else { return }
            if note == seen, note != .getting { note = nil }
            refresh()
        }
    }

    @ObservationIgnored var onInstalled: (URL) -> Void = { _ in }

    @ObservationIgnored private let glossaries = OurGlossaries(
        repo: OurRepo(quiet: Tuning.quiet, whole: Tuning.whole),
        // Always this name, also when the app gets another one. Or it would no longer know which folders it made.
        records: .applicationSupportDirectory.appending(path: "dev.glossaries"))
    @ObservationIgnored private var folder = place
    @ObservationIgnored private var news: News?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var checking: Task<Void, Never>?

    /// Where they go, unless there is something already.
    static let place = URL.homeDirectory.appending(path: "Glossaries")

    /// Looks what is new in this folder, now and from time to time. That goes on by itself after sleep.
    func follow(_ folder: URL) {
        if folder != self.folder, offer != .arriving { stop() }
        self.folder = folder
        checking?.cancel()
        checking = Task {
            while !Task.isCancelled {
                await look()
                try? await Task.sleep(for: Tuning.look)
            }
        }
    }

    private func look() async {
        let folder = folder
        // First what it knows without going online, because that can take a while.
        for age in [.infinity, Tuning.check] {
            let new = await glossaries.news(in: folder, checkAfter: age)
            guard folder == self.folder else { return }
            (news, isOurs) = (new, new != nil)
            if !isShown { refresh() }
        }
    }

    /// Shows the news, unless there is something you have not seen yet.
    private func refresh() {
        switch note {
        case nil, .news: note = news.flatMap { $0.new + $0.updated > 0 ? .news($0) : nil }
        default: break
        }
    }

    private func whenOutOfSight(_ change: @escaping () -> Void) {
        Task {
            try? await Task.sleep(for: Panel.untilGone)
            change()
        }
    }

    /// You chose another folder in the meantime.
    private func stop() {
        work?.cancel()
        (offer, note, news, isOurs) = (.open, nil, nil, false)
    }

    /// You want something else after all. What is in its folder already stays.
    func stopInstalling() { if offer == .getting { stop() } }

    /// The panel shows what is in the folder.
    func arrived() { if offer == .arriving { offer = .open } }

    /// The app was quit before you could read where they are.
    func sayWhere(count: Int) { if note == nil { note = .installed(Installed(folder: folder, count: count), left: nil) } }

    /// For the ones you make yourself.
    func makeFolder() throws -> URL { try glossaries.makeFolder(at: Self.place) }

    /// In the folder the app made for your own, or else in a new one.
    /// - Parameter left: the folder you chose before, if the app cannot find it.
    func install(leaving left: URL?) {
        guard !isInstalling else { return }
        offer = .getting
        let folder = folder
        work = Task {
            do {
                var (new, result) = (folder, Note?.none)
                if let outcome = try await glossaries.install(in: folder) {
                    result = .done(outcome)
                } else {
                    let installed = try await glossaries.install(at: Self.place)
                    (new, result) = (installed.folder, .installed(installed, left: left))
                }
                written = await glossaries.written
                if Task.isCancelled { return }
                (offer, note) = (.arriving, result)
                onInstalled(new)
            } catch {
                if !Task.isCancelled { offer = .failed(Trouble(error)) }
            }
        }
    }

    func getLatest() {
        guard isOurs, note != .getting else { return }
        note = .getting
        let folder = folder
        work = Task {
            let result: Note
            do { result = .done(try await glossaries.update(folder)) } catch { result = .failed(Trouble(error)) }
            written = await glossaries.written
            if Task.isCancelled { return }
            note = result
            await look()
        }
    }
}
