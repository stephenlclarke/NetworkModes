import XCTest
@testable import NetworkModesCore

private struct ReaderRunner: SystemCommandRunning {
    var passwordPresent = true
    var invalidIdle = false
    var invalidPassword = false
    var unreadablePassword = false
    var onPower = false
    var ruleEnabled = false

    func run(_ command: SystemCommand) throws -> CommandResult {
        let key = command.arguments.last ?? ""
        var result = ""
        var status: Int32 = 0
        switch key {
        case "--getglobalstate": result = "Firewall is blocking all non-essential incoming connections. (State = 2)"
        case "--getblockall": result = "Firewall is blocking all non-essential incoming connections."
        case "--getstealthmode": result = "Firewall stealth mode is on"
        case "custom": result = "Battery Power:\n displaysleep 5\nAC Power:\n displaysleep 5\n"
        case "idleTime": result = invalidIdle ? "unknown" : "300"
        case "askForPassword", "askForPasswordDelay":
            result = invalidPassword ? "unknown" : key == "askForPassword" ? "1" : "0"
            status = passwordPresent ? 0 : 1
            if !passwordPresent { result = "Error: Could not find key '\(key)' in domain 'com.apple.screensaver'." }
            if unreadablePassword { status = 1; result = "Permission denied" }
        case "batt": result = onPower ? "Now drawing from 'AC Power'" : "Now drawing from 'Battery Power'"
        case "status": result = "FileVault is On."
        default: status = ruleEnabled ? 0 : 1
        }
        return CommandResult(status: status, output: result)
    }
}

final class ReaderTests: XCTestCase {
    func testReadCompletePublicState() throws {
        let live = try SettingsReader(runner: ReaderRunner()).read()
        XCTAssertEqual(live.settings, .publicMode)
        XCTAssertFalse(live.onPower)
        XCTAssertTrue(live.fileVaultOn)
    }

    func testMissingPreferenceKeysAndPowerRule() throws {
        let live = try SettingsReader(runner: ReaderRunner(passwordPresent: false, onPower: true, ruleEnabled: true)).read()
        XCTAssertNil(live.settings.requirePassword)
        XCTAssertNil(live.settings.passwordDelaySeconds)
        XCTAssertTrue(live.onPower)
        XCTAssertTrue(live.settings.powerRuleEnabled)
    }

    func testInvalidPreferencesAndUnknownOutputFailClosed() {
        XCTAssertThrowsError(try SettingsReader(runner: ReaderRunner(invalidIdle: true)).read())
        XCTAssertThrowsError(try SettingsReader(runner: ReaderRunner(invalidPassword: true)).read())
        XCTAssertThrowsError(try SettingsReader(runner: ReaderRunner(unreadablePassword: true)).read())
        XCTAssertThrowsError(try SettingsReader.displayTimeouts("Battery Power:\n displaysleep 5"))
        XCTAssertThrowsError(try SettingsReader.firewallFlag("???", enabled: "yes", disabled: "no"))
        XCTAssertFalse(try SettingsReader.firewallFlag("disabled", enabled: "on", disabled: "disabled"))
        XCTAssertTrue(try SettingsReader.firewallEnabled("Firewall is enabled. (State = 1)"))
        XCTAssertFalse(try SettingsReader.firewallEnabled("Firewall is disabled. (State = 0)"))
        XCTAssertThrowsError(try SettingsReader.firewallEnabled("unknown"))
    }
}
