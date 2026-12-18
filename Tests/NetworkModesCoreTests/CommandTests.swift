import XCTest
@testable import NetworkModesCore

final class CommandTests: XCTestCase {
    func testShellQuotingDoesNotExecuteProfileText() throws {
        let payload = "Home'; printf INJECTED; '$(printf BAD)`printf BAD`"
        let command = SystemCommand("/usr/bin/printf", ["%s", payload])
        XCTAssertEqual(try CommandRunner().checked(SystemCommand("/bin/sh", ["-c", command.shell])), payload)
        XCTAssertFalse(try CommandPlan(settings: .publicMode).privilegedScript.contains(payload))
    }

    func testPublicCommandPlanAndOriginalHomeRestoration() throws {
        let publicPlan = try CommandPlan(settings: .publicMode)
        XCTAssertTrue(publicPlan.privilegedScript.hasPrefix("set -eu\n"))
        XCTAssertTrue(publicPlan.privileged.contains(SystemCommand(
            "/usr/libexec/ApplicationFirewall/socketfilterfw", ["--setblockall", "on"])))
        XCTAssertTrue(publicPlan.userPreferences.contains(SystemCommand(
            "/usr/bin/defaults", ["write", "com.apple.screensaver", "askForPasswordDelay", "-int", "0"])))
        XCTAssertFalse(publicPlan.usePowerRule)
        var home = SecuritySettings.publicMode
        home.firewallEnabled = false
        home.blockIncoming = false
        home.stealthMode = false
        home.batteryDisplayMinutes = 10
        home.powerDisplayMinutes = 0
        home.screenSaverSeconds = 10800
        home.requirePassword = nil
        home.passwordDelaySeconds = nil
        home.powerRuleEnabled = true
        let plan = try CommandPlan(settings: home)
        XCTAssertEqual(plan.privileged.last?.arguments, ["-c", "displaysleep", "0"])
        XCTAssertTrue(plan.privileged.contains(SystemCommand(
            "/usr/libexec/ApplicationFirewall/socketfilterfw", ["--setglobalstate", "off"])))
        XCTAssertEqual(plan.userPreferences[0].arguments.last, "10800")
        XCTAssertEqual(plan.userPreferences[1].arguments, ["delete", "com.apple.screensaver", "askForPassword"])
        XCTAssertEqual(plan.userPreferences[2].arguments, ["delete", "com.apple.screensaver", "askForPasswordDelay"])
        XCTAssertTrue(plan.usePowerRule)
        home.powerDisplayMinutes = -1
        XCTAssertThrowsError(try CommandPlan(settings: home))
    }

    func testCommandFailureAndLaunchFailure() throws {
        let result = try CommandRunner().run(SystemCommand("/usr/bin/false", []))
        XCTAssertNotEqual(result.status, 0)
        XCTAssertThrowsError(try CommandRunner().checked(SystemCommand("/bin/sh", ["-c", "printf 'failure\\n' >&2; exit 3"])))
        XCTAssertThrowsError(try CommandRunner().run(SystemCommand("/does/not/exist", [])))
    }

    func testReapplyingPublicNeverDowngradesBlockAllState() throws {
        for initial in [0, 1, 2] {
            var state = initial
            var hasBlocked = initial == 2
            for command in try CommandPlan(settings: .publicMode).privileged {
                switch command.arguments {
                case ["--setblockall", "on"]: state = 2
                case ["--setblockall", "off"]: state = state == 2 ? 1 : state
                case ["--setglobalstate", "on"]: state = 1
                case ["--setglobalstate", "off"]: state = 0
                default: break
                }
                if hasBlocked { XCTAssertEqual(state, 2, "Public must keep block-all active throughout the change") }
                hasBlocked = hasBlocked || state == 2
            }
            XCTAssertEqual(state, 2)
        }
    }
}
