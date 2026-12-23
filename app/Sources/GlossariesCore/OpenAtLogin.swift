import Observation

public enum LoginStatus: Sendable {
    case off, on
    /// Switched off in System Settings. macOS lets only you switch it on again, there.
    case needsYou
}

/// How macOS opens an app when you log in.
@MainActor
public protocol LoginItem {
    var status: LoginStatus { get }
    func add() throws
    func remove() throws
}

/// Shows what macOS really does, because you can change it in System Settings too.
@MainActor
@Observable
public final class OpenAtLogin {
    public private(set) var status: LoginStatus
    /// What you wanted and macOS refused.
    private var refused: LoginStatus?
    public var failed: Bool { refused != nil }

    @ObservationIgnored private let item: LoginItem

    public init(_ item: LoginItem) {
        self.item = item
        status = item.status
    }

    public func set(_ on: Bool) {
        // What counts is what macOS says after it.
        do { on ? try item.add() : try item.remove() } catch {}
        let wanted: LoginStatus = on ? .on : .off, now = item.status
        refused = now == wanted || now == .needsYou ? nil : wanted
        status = now
    }

    public func look() {
        let now = item.status
        if now == refused { refused = nil }
        if now != status { status = now }
    }
}
