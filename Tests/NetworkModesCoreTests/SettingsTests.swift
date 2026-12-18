import XCTest
@testable import NetworkModesCore

final class SettingsTests: XCTestCase {
    func testPublicSettingsAndSummary() throws {
        let settings = try SecuritySettings.publicMode.validated()
        XCTAssertTrue(settings.firewallEnabled)
        XCTAssertTrue(settings.blockIncoming)
        XCTAssertTrue(settings.stealthMode)
        XCTAssertEqual(settings.passwordDelaySeconds, 0)
        XCTAssertEqual(settings.protectionSummary, "Incoming connections blocked")
        XCTAssertTrue(settings.isPublicSafe)
        var home = settings
        home.blockIncoming = false
        XCTAssertFalse(home.isPublicSafe)
        XCTAssertEqual(home.protectionSummary, "Saved app rules allowed")
        home.firewallEnabled = false
        home.stealthMode = false
        XCTAssertEqual(home.protectionSummary, "Firewall off")
    }

    func testRejectsInvalidSettings() {
        let mutations: [(inout SecuritySettings) -> Void] = [
            { $0.batteryDisplayMinutes = -1 }, { $0.batteryDisplayMinutes = 181 },
            { $0.powerDisplayMinutes = -1 }, { $0.powerDisplayMinutes = 181 },
            { $0.screenSaverSeconds = -1 }, { $0.screenSaverSeconds = 86401 },
            { $0.requirePassword = 2 }, { $0.passwordDelaySeconds = -1 },
            { $0.passwordDelaySeconds = 86401 }, { $0.firewallEnabled = false },
        ]
        for mutate in mutations {
            var settings = SecuritySettings.publicMode
            mutate(&settings)
            XCTAssertThrowsError(try settings.validated())
        }
    }

    func testDefaultKeysAndBoundaryValuesArePreserved() throws {
        var settings = SecuritySettings.publicMode
        settings.firewallEnabled = false
        settings.blockIncoming = false
        settings.stealthMode = false
        settings.requirePassword = nil
        settings.passwordDelaySeconds = nil
        settings.batteryDisplayMinutes = 0
        settings.powerDisplayMinutes = 180
        settings.screenSaverSeconds = 86400
        XCTAssertEqual(try settings.validated(), settings)
        settings.requirePassword = 0
        settings.passwordDelaySeconds = 86400
        XCTAssertNoThrow(try settings.validated())
    }

    func testPowerRuleMatchingDoesNotAcceptBatteryDrift() {
        var home = SecuritySettings.publicMode
        home.powerRuleEnabled = true
        home.screenSaverSeconds = 10800
        var onPower = home
        onPower.screenSaverSeconds = 0
        XCTAssertTrue(home.matches(onPower, onPower: true))
        XCTAssertFalse(home.matches(onPower, onPower: false))
        XCTAssertTrue(home.matches(home, onPower: false))
        onPower.stealthMode = false
        XCTAssertFalse(home.matches(onPower, onPower: true))
    }

    func testSwitchResultShowsMatchesDifferencesAndMissingReadback() {
        var profile = SecuritySettings.publicMode
        profile.powerRuleEnabled = true
        profile.requirePassword = nil
        var actual = profile
        actual.blockIncoming = false
        actual.screenSaverSeconds = 0
        actual.passwordDelaySeconds = 35
        let live = LiveSettings(settings: actual, onPower: true, fileVaultOn: false)
        let rows = profile.results(comparedWith: live)
        XCTAssertEqual(rows.count, 9)
        XCTAssertEqual(rows.filter { $0.status == "Differs" }.map(\.name),
                       ["Block incoming connections", "Password delay"])
        XCTAssertEqual(rows.first { $0.name == "Screen saver" },
                       SettingResult(setting: .screenSaver, expected: "Never", actual: "Never"))
        XCTAssertEqual(rows.first { $0.name == "Require password" }?.expected, "macOS default")
        XCTAssertEqual(rows.first { $0.name == "Password delay" }?.actual, "35 s")
        XCTAssertTrue(profile.results(comparedWith: nil).allSatisfy { $0.actual == nil && $0.status == "Unverified" })
    }

    func testErrorDescriptionsAreActionable() {
        let errors: [ModeError] = [.invalidSettings, .invalidName, .missingProfile, .noHomeSnapshot,
                                  .unreadableSetting("test"), .commandFailed("test failure")]
        for error in errors { XCTAssertFalse(error.localizedDescription.isEmpty) }
    }
}
