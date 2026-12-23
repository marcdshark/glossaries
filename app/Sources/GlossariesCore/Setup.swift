/// The four steps from opening the app for the first time to seeing a glossary while you talk, and what it remembers of them.
public struct Setup: Equatable, Sendable {
    public enum Step: String, CaseIterable, Sendable { case glossaries, key, permission, tryIt }

    public enum Choice: String, Sendable {
        case ours, own
        /// One you had already.
        case folder
    }

    /// Nil once it is done. It never comes back after that.
    public private(set) var step: Step?
    public private(set) var choice: Choice?
    public private(set) var isAllowed = false
    private var hasWorked: Bool
    /// The ids of the glossaries you had when you copied the message for your own. Until the setup is done, so the app still expects them after a restart.
    public private(set) var had: [String]?
    /// You went to System Settings for the permission.
    public private(set) var hasAsked: Bool
    /// You want to make your own, and the folder for it is gone. Back takes you to where you were.
    public private(set) var isLost = false
    /// You are dictating in the last step, with your glossaries in front of you.
    public private(set) var isTrying = false

    /// The permission was there before. So it is not the first time you give it, and something went wrong.
    public var isBroken: Bool { hasWorked && !isAllowed }
    /// The app may find out by trying whether it can listen. Any earlier, macOS could ask for the permission out of nowhere.
    public var mayTry: Bool { hasAsked || hasWorked }
    public var canGoBack: Bool { step != nil && (isLost || step != .glossaries || choice == .own) }

    /// - Parameter saved: all settings of the app. Before it had these steps it saved other things.
    public init(saved: [String: Any], isAllowed: Bool) {
        choice = (saved["setupChoice"] as? String).flatMap(Choice.init)
        had = saved["setupHad"] as? [String]
        hasAsked = saved["hasAsked"] as? Bool ?? false
        let hasFolder = saved["folder"] != nil, hasKey = saved["keyCode"] != nil
        // Without the permission you could not open a glossary.
        let wasUsed = saved["isSettingUp"] as? Bool == false || (saved["recentUsed"] as? [String])?.isEmpty == false
        hasWorked = saved["hasWorked"] as? Bool ?? wasUsed
        if let step = saved["setupStep"] as? String {
            self.step = Step(rawValue: step)
        } else if !hasWorked, !(hasFolder && hasKey && isAllowed) {
            step = !hasFolder ? .glossaries : !hasKey ? .key : .permission
        }
    }

    public var saved: [String: Any] {
        [
            "setupStep": step?.rawValue ?? "done", "setupChoice": choice?.rawValue ?? "", "setupHad": had ?? "",
            "hasWorked": hasWorked, "hasAsked": hasAsked,
        ]
    }

    /// For your own you first paste the message, and a folder must have glossaries in it. Ours arrive while you go on.
    /// - Parameter had: for your own, the ids of the ones you have already.
    public mutating func choose(_ new: Choice, having had: [String]? = nil) {
        guard step != nil else { return }
        (choice, isLost, self.had) = (new, false, had)
        if step == .glossaries, new == .ours { step = .key }
    }

    public mutating func lost() { isLost = step != nil }
    public mutating func asked() { hasAsked = true }

    /// The app has read your folder.
    public mutating func looked(hasGlossaries: Bool, isThere: Bool) {
        if isThere { isLost = false }
        if step == .glossaries, choice == .folder, hasGlossaries { step = .key }
    }

    public mutating func next() {
        switch step {
        case .glossaries where choice != nil: step = .key
        case .key: step = isAllowed ? .tryIt : .permission
        default: break
        }
    }

    public mutating func back() {
        if isLost { return isLost = false }
        switch step {
        case .glossaries: choice = nil
        case .key:
            step = .glossaries
            if choice != .own { choice = nil }
        case .permission, .tryIt: step = .key
        case nil: break
        }
    }

    /// Whether macOS lets the app notice your key now.
    public mutating func allowed(_ isAllowed: Bool) {
        self.isAllowed = isAllowed
        hasWorked = hasWorked || isAllowed
        if step == .permission, isAllowed { step = .tryIt } else if step == .tryIt, !isAllowed { (step, isTrying) = (.permission, false) }
    }

    /// You started or stopped dictating, or the glossaries came or went meanwhile.
    public mutating func dictates(_ isDictating: Bool, hasGlossaries: Bool) {
        isTrying = step == .tryIt && isDictating && hasGlossaries
    }

    /// Long enough to read something, so that was the last step.
    public mutating func triedLongEnough() { if isTrying { (step, isTrying, had) = (nil, false, nil) } }

    /// You asked for ours, and the app quit before they were there.
    public func isStillGetting(_ library: Library, isFirstFolder: Bool) -> Bool {
        guard let step, step != .glossaries, choice == .ours else { return false }
        return isFirstFolder || library.folder == .found && library.glossaries.isEmpty
    }
}
