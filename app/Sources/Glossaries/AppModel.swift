import AppKit
import GlossariesCore
import Observation

/// Connects the key, the panel state, the glossaries and the saved choices.
@MainActor
@Observable
final class AppModel {
    /// How long a modifier must be held alone before it counts as dictating, so Fn+arrow does not flash the panel.
    private static let holdDelay: Duration = .milliseconds(250)

    private(set) var library = Library(settle: Tuning.settle, patience: Tuning.patience)
    var glossaries: [Glossary] { library.glossaries }
    private(set) var appearance = PanelState.Appearance.hidden
    /// The first time. Saved, because macOS may restart the app halfway.
    private(set) var setup: Setup { didSet { for (key, value) in setup.saved { defaults.set(value, forKey: key) } } }
    var isAllowed: Bool { setup.isAllowed }

    /// The app has just started and says for a moment that it is ready.
    private(set) var isGreeting = false
    /// The panel says something instead of showing a glossary.
    var isMessage: Bool { setup.step != nil && !setup.isTrying || saysBroken || isGreeting || glossaries.isEmpty || own.step != nil }
    private var isReading: Bool { appearance != .hidden && !isMessage }
    /// The panel says that your key stopped working. When you open it by hand after that, you get your glossaries, because those need no key.
    var saysBroken: Bool { tellsBroken && !isAllowed }
    private var tellsBroken = false
    /// While you set up, what is in a folder you did not choose does not count.
    var hasGlossaries: Bool { !glossaries.isEmpty && (setup.step == nil || !isFirstFolder) }

    private(set) var own = OwnMaker()
    let ours = Ours()
    /// You never chose a folder, so one that is missing is no problem yet.
    var isFirstFolder: Bool { defaults.string(forKey: "folder") == nil }
    /// The folder you chose, or that the app made, is gone for now. Maybe its disk is not connected.
    var isOutOfReach: Bool { !isFirstFolder && !FileManager.default.fileExists(atPath: folder.path) }

    var folder: URL {
        didSet {
            defaults.set(folder.path, forKey: "folder")
            ours.follow(folder)
            own.follow(folder)
            watch.stop()
            watch = Self.watch(folder)
            follow(watch)
            if own.step == .moved { open() } else { show(state.appearance) }
        }
    }
    @ObservationIgnored private(set) lazy var keys = Keys(
        defaults: defaults, onChoosing: { [weak self] in self?.handle(.keysIgnored) },
        onDictationKey: { [weak self] in self?.resetState() }, onShortcut: { [weak self] in self?.perform($0) })
    var mode: PanelState.Mode { didSet { defaults.set(mode.rawValue, forKey: "mode"); resetState() } }

    /// The panel shows it straight away.
    var textSize: TextSize {
        didSet {
            defaults.set(textSize.rawValue, forKey: "textSize")
            isSample = isSample || appearance == .hidden || isGreeting
            open()
        }
    }
    /// The panel is only open to show the text size, so it goes together with the settings.
    @ObservationIgnored private var isSample = false

    /// The size you gave the panel by dragging its edges.
    private(set) var ownSize: OwnSize {
        didSet {
            defaults.set(ownSize.width, forKey: "width")
            defaults.set(ownSize.height, forKey: "height")
        }
    }
    /// The edge under the mouse, or the one you hold.
    private(set) var edge: PanelEdge?

    /// How big the glossary is when the window is bigger, while a larger message dissolves next to it.
    var room: CGSize?

    /// The full list, or one glossary.
    private(set) var page = Page.list
    /// Counts the pages you went to. A glossary that is renamed while you read it is still the same visit.
    private(set) var visit = 0
    private var recents: Recents {
        didSet {
            defaults.set(recents.row, forKey: "recentRow")
            defaults.set(recents.used, forKey: "recentUsed")
        }
    }
    /// The recent glossaries, without the ones whose file is gone.
    var row: [Glossary] { recents.row.compactMap(glossary) }
    /// Where that page came from: 1 is the right, -1 the left. Not observed, so a page that is on its way out never turns around.
    @ObservationIgnored private(set) var side = 1.0
    /// How far your fingers went sideways, while it is not yet enough to switch.
    private(set) var pull = 0.0

    /// The panel shows search. Also while it dissolves with the panel.
    private(set) var isSearching = false
    /// Search has the keyboard, and what you type is in a window of its own.
    private(set) var isTyping = false
    var query = "" {
        didSet { find() }
    }
    /// Best first.
    private(set) var results: [Finder.Match] = []
    /// The place of the one Return picks.
    private(set) var selected = 0
    var selectedResult: Finder.Match? { showsResults && results.indices.contains(selected) ? results[selected] : nil }
    /// What you picked last, so its term can be shown and marked.
    private(set) var picked: Finder.Match?
    /// While you typed nothing yet, you keep seeing what you were reading.
    var showsResults: Bool { isSearching && !query.trimmingCharacters(in: .whitespaces).isEmpty }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var state: PanelState
    @ObservationIgnored private var finder = Finder([])
    /// There were no glossaries, and you went nowhere since. So you go back to what you were reading once that is there.
    @ObservationIgnored private var isAway = true
    @ObservationIgnored private var watch: FolderWatch
    /// Lets you choose another folder.
    @ObservationIgnored var chooseFolder: () -> Void = {}
    @ObservationIgnored var openSettings: () -> Void = {}
    @ObservationIgnored private var holdTimer: Task<Void, Never>?
    @ObservationIgnored private var greetingTimer: Task<Void, Never>?
    @ObservationIgnored private var restTimer: Task<Void, Never>?
    @ObservationIgnored private var tryTimer: Task<Void, Never>?
    @ObservationIgnored private var mouse = CGPoint.zero
    @ObservationIgnored private var listener: KeyListener?
    @ObservationIgnored private lazy var panel = Panel(model: self)

    init() {
        let folder = defaults.string(forKey: "folder").map { URL(filePath: $0) }
            ?? Ours.place
        (self.folder, watch) = (folder, Self.watch(folder))
        recents = Recents(row: defaults.stringArray(forKey: "recentRow") ?? [], used: defaults.stringArray(forKey: "recentUsed") ?? [])
        textSize = defaults.string(forKey: "textSize").flatMap(TextSize.init) ?? .normal
        mode = defaults.string(forKey: "mode").flatMap(PanelState.Mode.init) ?? .press
        setup = Setup(saved: defaults.dictionaryRepresentation(), isAllowed: KeyListener.isAllowed)
        ownSize = OwnSize(width: defaults.object(forKey: "width") as? CGFloat, height: defaults.object(forKey: "height") as? CGFloat)
        state = PanelState(key: DictationKey(code: 0), mode: .press)
        resetState()
        keys.onStop = { [weak self] in self?.panel.setChoosingKey(false) }
        ours.onInstalled = { [weak self] in self?.folder = $0 }
        ours.follow(folder)
        Task { await start() }
    }

    func open() { byHand(.open) }
    func close() { handle(.close) }
    /// For the menu bar icon.
    func toggle() { byHand(.toggle) }

    private func byHand(_ event: PanelState.Event) {
        if appearance == .hidden { tellsBroken = false }
        handle(event)
    }

    /// Says that your key stopped working, and what to do about it.
    func tellBroken() {
        tellsBroken = true
        handle(.open)
    }

    private func perform(_ shortcut: Shortcut) {
        // The keys you hold for it may include your dictation key, and this is no dictating.
        handle(.otherInput)
        let wasOpen = appearance != .hidden && !isGreeting
        switch shortcut {
        case .toggle: toggle()
        case .search:
            if !wasOpen { open() }
            if !isMessage { toggleSearch() }
        case .previous, .next:
            // Solid, so you see which one it is. If it was closed, you first get the one you had open last.
            open()
            if wasOpen, !isMessage, let next = page.moved(by: shortcut == .next ? 1 : -1, in: row.map(\.id)) { turn(to: next) }
        }
    }

    /// Where the panel opens, with a glossary or with a message.
    var panelPlace: CGRect? { panel.place(isMessage: true).flatMap { panel.place(isMessage: false)?.union($0) } }

    func settingsClosed() {
        keys.cancel()
        ours.seen()
        if isSample, !state.isDictating { close() }
        isSample = false
    }

    func glossary(_ id: String) -> Glossary? { glossaries.first { $0.id == id } }

    func turn(to new: Page, picked match: Finder.Match? = nil) {
        // Its file may be gone by now.
        let new = new.after(renamed: [:], in: glossaries)
        picked = match
        isAway = glossaries.isEmpty
        if case .glossary(let id) = new { recents.use(id, most: Tuning.recents) }
        go(to: new)
        pull = 0
        endSearch()
    }

    private func go(to new: Page) {
        guard new != page else { return }
        side = place(of: new) < place(of: page) ? -1 : 1
        page = new
        visit += 1
        updateOurs()
    }

    /// Whether you can see what it says about our glossaries.
    private func updateOurs() {
        ours.isOpen = appearance != .hidden
        // Not while you only try your key, because that may be too short to read it.
        ours.isShown = ours.isOpen && !isMessage && page == .list && setup.step == nil
    }

    /// The full list stands before the first of the row.
    private func place(of page: Page) -> Int { row.firstIndex { .glossary($0.id) == page } ?? -1 }

    /// The full list, and with a second click back to what you were reading.
    func toggleList() { turn(to: page == .list && !showsResults ? lastPage : .list) }

    /// Our glossaries, in a folder that is there.
    func useOurs() {
        setUp { $0.choose(.ours) }
        if setup.step != nil, ours.isOurs, !glossaries.isEmpty {
            // They are there already. You went back, or you had the app before.
            defaults.set(folder.path, forKey: "folder")
        } else {
            ours.install(leaving: isOutOfReach ? folder : nil)
        }
        askKey()
    }

    /// A folder you have.
    func use(_ folder: URL) {
        setUp { $0.choose(.folder) }
        self.folder = folder
    }

    // MARK: Setting up

    func nextStep() {
        setUp { $0.next() }
        askKey()
    }

    func previousStep() {
        setUp { $0.back() }
        askKey()
    }

    /// Every step goes through here, also when nobody clicked. So it never takes the keyboard.
    private func setUp(_ change: (inout Setup) -> Void) {
        var new = setup
        change(&new)
        guard new != setup else { return }
        let old = setup.step
        setup = new
        guard new.step != old else { return }
        // Your agent still has the message.
        own.end()
        if old == .key { keys.cancel() }
    }

    private func askKey() { if setup.step == .key, !keys.isChosen { chooseKey() } }

    /// The next key you press is your dictation key. Only call this straight from a click in the panel, because it takes the keyboard.
    func chooseKey() {
        guard appearance != .hidden else { return }
        keys.choose(for: .dictation)
        panel.setChoosingKey(true)
    }

    func choose(_ mode: PanelState.Mode) {
        self.mode = mode
        nextStep()
    }

    /// Opens the app anew, because macOS may only let it notice your key after that.
    func reopen() {
        let anew = NSWorkspace.OpenConfiguration()
        anew.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: anew) { app, _ in
            if app != nil { Task { @MainActor in NSApp.terminate(nil) } }
        }
    }

    /// Says how to add to your glossaries.
    func addOrEdit() {
        if isOutOfReach { return sayOutOfReach() }
        own.offer()
        open()
    }

    /// The panel says it once it has looked. It never makes another folder in the meantime, because yours may come back.
    private func sayOutOfReach() {
        own.end()
        setUp { $0.lost() }
        lookAgain()
        open()
    }

    /// Copies the message for your agent. If there is no folder yet that you chose or the app made, it makes one now.
    func makeOwn() {
        if isOutOfReach { return sayOutOfReach() }
        // Or that would come in a folder of its own, and the app would go on with that one.
        ours.stopInstalling()
        var there = library
        if isFirstFolder, !hasGlossaries {
            guard let new = try? ours.makeFolder() else { return own.fail() }
            folder = new
            // It is empty. The app may still know glossaries from a folder that was there already.
            there = Library(settle: Tuning.settle, patience: Tuning.patience)
        }
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(AgentMessage.text(for: folder), forType: .string) else { return }
        own.copied(for: folder, there)
        setUp { $0.choose(.own, having: there.glossaries.map(\.id)) }
    }

    /// Back to your glossaries, or to the other choices.
    func endOwn() {
        own.end()
        show(state.appearance)
    }

    /// Shows what your agent made: that one, or the full list when there are more.
    private func welcomeOwn(_ made: [Glossary]) {
        turn(to: made.count == 1 ? .glossary(made[0].id) : .list)
        // Solid again, because you were in another app.
        if appearance != .hidden { handle(.open) }
    }

    func toggleSearch() { handle(isSearching ? .searchEnded : .searchBegan) }

    /// Gives the keyboard back to the app you were in.
    func endSearch() { if isSearching { handle(.searchEnded) } }

    func select(_ step: Int) { selected = max(0, min(selected + step, results.count - 1)) }

    func pick(_ match: Finder.Match) { turn(to: .glossary(match.glossary.id), picked: match) }

    /// With nothing typed, what it found last stays, because that is still dissolving.
    private func find() { if showsResults { (results, selected) = (finder.find(query, most: Tuning.results), 0) } }

    func swiped(_ answer: Swipe.Answer) {
        switch answer {
        case .pull(let distance): pull = distance
        case .step(let step): if let next = page.moved(by: step, in: row.map(\.id)) { turn(to: next) } else { pull = 0 }
        case .scroll: pull = 0
        case .wait, .nothing: break
        }
    }

    /// The glossary you had open last. The full list when there is none, or when its file is gone.
    var lastPage: Page { recents.last.flatMap(glossary).map { .glossary($0.id) } ?? .list }

    /// The app was started, or opened again while it runs. When there is something to do first, the panel stays open to say so.
    /// Otherwise it only says for a moment that it is ready, once the glossaries are.
    func welcome() {
        guard appearance == .hidden || state.isGreeting else { return }
        if setup.step != nil || !isAllowed { tellBroken() } else if library.folder != .unread { greet() }
    }

    func backToStartingSize() {
        ownSize = OwnSize()
        panel.updateSize()
    }

    func resizeBegan(at edge: PanelEdge) {
        handle(.resizeBegan)
        self.edge = edge
    }

    func resizeEnded(from old: CGSize, to new: CGSize) {
        ownSize.remember(from: old, to: new)
        // Not when something closed the glossary while you were still holding the edge.
        guard state.isResizing else { return }
        handle(.resizeEnded)
        findEdge(isDragging: false)
    }

    private func greet() {
        handle(.greet)
        greetingTimer?.cancel()
        greetingTimer = Task {
            try? await Task.sleep(for: Tuning.greeting)
            if !Task.isCancelled { handle(glossaries.isEmpty ? .needsYou : .greeted) }
        }
    }

    /// Adds the app to the Input Monitoring list, then opens that list.
    func askPermission() {
        setUp { $0.asked() }
        CGRequestListenEventAccess()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    /// Starts listening, or shows why it cannot. Then keeps checking, because the permission can come and go at any time.
    private func start() async {
        startListening()
        follow(watch)
        welcome()
        while true {
            try? await Task.sleep(for: isAllowed ? .seconds(5) : .seconds(1))
            if !isAllowed {
                let isReading = isReading
                startListening()
                // Not over a glossary you opened by hand.
                if isAllowed { if setup.step != nil { handle(.open) } else if !isReading { greet() } }
            } else if !canListen {
                // A single wrong answer must not close what you are reading.
                try? await Task.sleep(for: .seconds(1))
                if !canListen { stopListening() }
            }
        }
    }

    private var isLetIn: Bool { KeyListener.isAllowed || setup.mayTry && KeyListener.hearsKeys }
    private var canListen: Bool { isLetIn && listener?.isListening == true }

    private func startListening() {
        guard isLetIn else { return setUp { $0.allowed(false) } }
        listener = KeyListener(
            onEvent: { [weak self] in self?.heard($0) },
            onGap: { [weak self] in
                guard let self, !KeyListener.isDown(keys.dictation.code) else { return }
                handle(.keyUp(keys.dictation.code))
            },
            onMouse: { [weak self] in self?.mouseMoved(to: $0, isDragging: $1) })
        listener?.followsMouse = appearance != .hidden
        setUp { $0.allowed(listener != nil) }
    }

    /// While you choose a key, the panel does not react to any. In the setup it only does once you try it.
    private func heard(_ event: PanelState.Event) {
        switch event {
        case .keyDown, .keyUp:
            if keys.choosing != nil { return keys.heardAnywhere(event) }
            guard (setup.step ?? .tryIt) == .tryIt else { return }
            let wasTrying = setup.isTrying
            handle(event)
            // Too short to read anything, so it says again how to try it.
            if wasTrying, !setup.isTrying, setup.step != nil { open() }
        default: handle(event)
        }
    }

    /// The permission is gone. Whatever the panel showed, it now says so.
    private func stopListening() {
        listener?.stop()
        listener = nil
        setUp { $0.allowed(false) }
        own.end()
        state = newState()
        tellBroken()
    }

    private static func watch(_ folder: URL) -> FolderWatch {
        FolderWatch(folder, settle: Tuning.settle, patience: Tuning.patience)
    }

    private func follow(_ watch: FolderWatch) {
        watch.start { [weak self] library, renamed in
            // Takes a moment, so not while you may be scrolling.
            let finder = Finder(library.glossaries)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // Not from the folder you had before.
                    guard let self, self.watch === watch else { return }
                    self.changed(to: library, finder, renamed: renamed)
                }
            }
        }
    }

    /// For the moments macOS may not report what changed: after sleep, and when a disk comes or goes.
    func lookAgain() { watch.check() }

    /// Files changed, or you chose another folder. You stay where you are, unless that is gone.
    private func changed(to new: Library, _ finder: Finder, renamed: [String: String] = [:]) {
        let isFirst = library.folder == .unread
        if library.folder != new.folder { ours.follow(folder) }
        ours.arrived()
        // The app was quit during the setup, and your agent still has the message.
        if isFirst, let had = setup.had { own.goOn(in: folder, had: had, hasArrived: recents.last != nil) }
        // Nothing changes under your eyes while you read or dictate. And only the first one opens by itself.
        let mayOpen = !isReading && !own.hasArrived
        let made = own.changed(to: new, except: ours.written.union(renamed.values))
        library = new
        setUp { $0.looked(hasGlossaries: hasGlossaries, isThere: library.folder == .found) }
        if !renamed.isEmpty { recents.follow(renamed) }
        let next = page.after(renamed: renamed, in: glossaries, backTo: isAway ? recents.last : nil)
        // One with a new name is still the same visit.
        if page == .list || next == .list { go(to: next) } else if next != page { page = next }
        isAway = glossaries.isEmpty || isAway && page == .list
        // Otherwise you would be taken to it again when an older version comes back.
        if let match = picked, glossary(match.glossary.id) != match.glossary { picked = nil }

        let (result, place) = (selectedResult, selected)
        self.finder = finder
        find()
        selected = results.place(of: result) ?? max(0, min(place, results.count - 1))

        for one in made { recents.add(one.id, most: Tuning.recents) }
        if mayOpen, !made.isEmpty { welcomeOwn(made) }
        // A message has no place for search.
        if isMessage { endSearch() }
        tried()
        show(state.appearance)
        if isFirst {
            // You have not seen the full list yet, which is where it says so.
            if setup.step != nil, setup.choice == .ours, hasGlossaries { ours.sayWhere(count: glossaries.count) }
            if setup.isStillGetting(library, isFirstFolder: isFirstFolder) { ours.install(leaving: nil) }
            welcome()
        }
    }

    /// You are dictating with a glossary in front of you. Once you had the time to read something, that ends the setup.
    private func tried() {
        let wasTrying = setup.isTrying
        setUp { $0.dictates(state.isDictating, hasGlossaries: hasGlossaries) }
        guard setup.isTrying != wasTrying else { return }
        tryTimer?.cancel()
        guard setup.isTrying else { return }
        tryTimer = Task {
            try? await Task.sleep(for: Tuning.tried)
            guard !Task.isCancelled else { return }
            setUp { $0.triedLongEnough() }
            updateOurs()
        }
    }

    private func resetState() {
        // What you opened by hand stays, and so do the messages while you choose your key.
        let wasGreeting = state.isGreeting
        let stays = state.appearance != .hidden && (setup.step != nil || !state.isDictating)
        state = newState()
        if wasGreeting { greet() } else { handle(stays ? .open : .close) }
    }

    private func newState() -> PanelState {
        PanelState(key: keys.dictation, mode: mode, nudge: Tuning.nudge)
    }

    private func handle(_ event: PanelState.Event) {
        let wasDictating = state.isDictating
        state.handle(event)
        // You want your notes now, not how to make more. Maybe you are answering your agent, so it still expects one.
        if state.isDictating, !wasDictating, !glossaries.isEmpty { own.end() }
        // Before anything else, so the keyboard is back before you say a word.
        // What you see stays when it dissolves with the panel. Otherwise the glossary would shine through.
        let searches = state.isSearching || isSearching && state.appearance == .hidden
        if isSearching != searches { isSearching = searches }
        if isTyping != state.isSearching {
            isTyping = state.isSearching
            if isTyping { (query, picked, pull) = ("", nil, 0) }
            panel.setSearching(isTyping)
        }
        tried()
        // The words stay while it dissolves.
        if state.appearance != .hidden, isGreeting != state.isGreeting { isGreeting = state.isGreeting }
        show(state.appearance)

        if !state.isWaitingForHold {
            holdTimer?.cancel()
            holdTimer = nil
        } else if holdTimer == nil {
            holdTimer = Task {
                try? await Task.sleep(for: Self.holdDelay)
                if !Task.isCancelled { handle(.heldLongEnough) }
            }
        }
    }

    private func show(_ new: PanelState.Appearance) {
        guard new != .hidden || appearance != .hidden else { return }
        defer { updateOurs() }
        if appearance == .hidden {
            own.opened(library, isFree: !saysBroken)
            turn(to: lastPage)
            lookAgain()
        }
        // The window comes first, so the view is there to be seen changing.
        panel.setShown(new != .hidden)
        if edge != nil, new != .solid || isMessage { edge = nil }
        if pull != 0, isMessage { pull = 0 }
        guard new != appearance else { return }
        let isOpening = appearance == .hidden
        appearance = new
        if new == .hidden {
            own.closed()
            if panel.isChoosingKey { keys.cancel() }
            isSample = false
            Task {
                try? await Task.sleep(for: Panel.untilGone)
                if appearance == .hidden, isSearching { isSearching = false }
            }
        }
        listener?.followsMouse = new != .hidden
        if isOpening {
            mouse = NSEvent.mouseLocation
            if panel.frame.touches(mouse) { handle(.mouseEntered) }
        }
    }

    /// Shows which edge you can take hold of here.
    private func findEdge(isDragging: Bool) {
        let new = isDragging || isMessage || !state.isMouseOver ? nil : PanelEdge(at: mouse, of: panel.frame, reach: Tuning.grab)
        if new != nil || edge != nil { panel.showPointer(for: new) }
        if new != edge { edge = new }
    }

    private func mouseMoved(to point: CGPoint, isDragging: Bool) {
        let distance = hypot(point.x - mouse.x, point.y - mouse.y)
        let closer = panel.frame.distance(to: mouse) - panel.frame.distance(to: point)
        mouse = point
        if isDragging {
            handle(.mouseDragged(distance: distance, closer: closer))
        } else if panel.frame.touches(point) {
            handle(.mouseEntered)
        } else {
            handle(.mouseLeft)
            handle(.mouseMoved(distance: distance, closer: closer))
        }
        if !state.isResizing { findEdge(isDragging: isDragging) }

        restTimer?.cancel()
        guard appearance == .solid, !state.isMouseOver else { return }
        restTimer = Task {
            try? await Task.sleep(for: Tuning.rest)
            if !Task.isCancelled { handle(.mouseRested) }
        }
    }
}

extension CGRect {
    /// Also on its outermost points, which `contains` leaves out at the top and on the right.
    fileprivate func touches(_ point: CGPoint) -> Bool { distance(to: point) == 0 }

    fileprivate func distance(to point: CGPoint) -> CGFloat {
        hypot(max(minX - point.x, 0, point.x - maxX), max(minY - point.y, 0, point.y - maxY))
    }
}
