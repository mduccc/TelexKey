import XCTest
@testable import TelexKeyKit

final class AppSettingsTests: XCTestCase {
    func testSettingsPersistAndGateApps() {
        let suite = "TelexKeyTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.isEnabled(for: "a.b"))
        settings.toggleExclusion(of: "a.b")
        settings.typing.modernTone = true
        settings.shortcut = .controlShiftV

        let reloaded = AppSettings(defaults: defaults)
        XCTAssertFalse(reloaded.isEnabled(for: "a.b"))
        XCTAssertTrue(reloaded.isEnabled(for: nil))
        XCTAssertTrue(reloaded.typing.modernTone)
        XCTAssertEqual(reloaded.shortcut, .controlShiftV)
        reloaded.vietnamese = false
        XCTAssertFalse(reloaded.isEnabled(for: nil))
    }

    func testOpenAtLoginTurnsOnOnceForInstalledReleases() {
        let suite = "TelexKeyLoginTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let installed = "/Applications/TelexKey.app"
        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.shouldTurnOnOpenAtLogin(isRelease: false, bundlePath: installed))
        XCTAssertFalse(settings.shouldTurnOnOpenAtLogin(isRelease: true, bundlePath: "/Volumes/TelexKey/TelexKey.app"))
        XCTAssertTrue(settings.shouldTurnOnOpenAtLogin(isRelease: true, bundlePath: installed))
        XCTAssertFalse(AppSettings(defaults: defaults).shouldTurnOnOpenAtLogin(isRelease: true, bundlePath: installed))
    }
}
