import Testing
@testable import GlossariesCore

@MainActor private final class FakeMac: LoginItem {
    var status = LoginStatus.off
    var refuses = false
    /// You switched it off in System Settings, so only you can switch it on again.
    var isDenied = false

    func add() throws {
        if refuses { throw Refused() }
        status = isDenied ? .needsYou : .on
        if isDenied { throw Refused() }
    }
    func remove() throws {
        if refuses { throw Refused() }
        status = .off
    }
    private struct Refused: Error {}
}

@MainActor @Suite struct OpeningAtLogin {
    private let mac = FakeMac()

    @Test func offUntilYouSwitchItOn() {
        let login = OpenAtLogin(mac)
        #expect(login.status == .off)
        #expect(!login.failed)
        #expect(mac.status == .off)
    }

    @Test func switchesOnAndOff() {
        let login = OpenAtLogin(mac)
        login.set(true)
        #expect(login.status == .on)
        login.set(false)
        #expect(login.status == .off)
        #expect(!login.failed)
    }

    @Test func showsWhatYouChangedInSystemSettings() {
        mac.status = .on
        let login = OpenAtLogin(mac)
        #expect(login.status == .on)
        mac.status = .needsYou
        login.look()
        #expect(login.status == .needsYou)
    }

    @Test func saysSoWhenOnlyYouCanSwitchItOn() {
        mac.isDenied = true
        let login = OpenAtLogin(mac)
        login.set(true)
        #expect(login.status == .needsYou)
        #expect(!login.failed)
    }

    @Test func neverPretendsItWorked() {
        mac.refuses = true
        let login = OpenAtLogin(mac)
        login.set(true)
        #expect(login.status == .off)
        #expect(login.failed)
        // Until it does, or you change your mind.
        login.look()
        #expect(login.failed)
        mac.refuses = false
        login.set(true)
        #expect(login.status == .on)
        #expect(!login.failed)
        mac.refuses = true
        login.set(false)
        #expect(login.status == .on)
        #expect(login.failed)
    }

    @Test func aFailureIsOverOnceSystemSettingsDidIt() {
        mac.refuses = true
        let login = OpenAtLogin(mac)
        login.set(true)
        mac.status = .on
        login.look()
        #expect(!login.failed)
    }
}
