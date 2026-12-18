import XCTest
@testable import NetworkModesCore

private final class RecordingRunner: SystemCommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [SystemCommand] = []
    let failure: @Sendable (SystemCommand) -> Bool

    init(failure: @escaping @Sendable (SystemCommand) -> Bool = { _ in false }) { self.failure = failure }

    var commands: [SystemCommand] { lock.withLock { recorded } }

    func run(_ command: SystemCommand) throws -> CommandResult {
        lock.withLock { recorded.append(command) }
        return CommandResult(status: failure(command) ? 1 : 0,
                             output: failure(command) ? "simulated failure" : "")
    }
}

final class ApplierTests: XCTestCase {
    func testPublicUsesOnlyGeneratedCommands() async throws {
        let runner = RecordingRunner()
        try await ProfileApplier(runner: runner).apply(.publicMode)
        XCTAssertTrue(runner.commands.contains { $0.executable == "/usr/bin/sudo" && $0.arguments.contains("-c") })
        XCTAssertTrue(runner.commands.contains { $0.arguments.first == "disable" })
        XCTAssertTrue(runner.commands.contains { $0.arguments.first == "bootout" })
        XCTAssertFalse(runner.commands.contains { $0.executable == "/usr/bin/osascript" })
    }

    func testMissingStayAwakeRuleDoesNotChangeAnything() async {
        let runner = RecordingRunner()
        var home = SecuritySettings.publicMode
        home.powerRuleEnabled = true
        do {
            try await ProfileApplier(runner: runner, home: URL(fileURLWithPath: "/missing-fixture")).apply(home)
            XCTFail("Expected the missing-rule error")
        } catch { XCTAssertTrue(runner.commands.isEmpty) }
    }

    func testRestoresHomeRuleAndDefaultPreferenceKeys() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let agents = root.appendingPathComponent("Library/LaunchAgents")
        let stateDirectory = root.appendingPathComponent("Library/Application Support/Power Screen Settings")
        try FileManager.default.createDirectory(at: agents, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
        try Data().write(to: agents.appendingPathComponent("local.power-screen.plist"))
        let runner = RecordingRunner()
        var home = SecuritySettings.publicMode
        home.powerRuleEnabled = true
        home.requirePassword = nil
        home.passwordDelaySeconds = nil
        home.screenSaverSeconds = 10800
        try await ProfileApplier(runner: runner, home: root, userID: 555).apply(home)
        XCTAssertTrue(runner.commands.contains { $0.arguments == ["enable", "gui/555/local.power-screen"] })
        XCTAssertTrue(runner.commands.contains { $0.arguments.first == "bootstrap" })
        XCTAssertTrue(runner.commands.contains { $0.arguments.first == "kickstart" })
        let state = try JSONSerialization.jsonObject(with: Data(contentsOf: stateDirectory.appendingPathComponent("state.json"))) as? [String: Any]
        XCTAssertEqual(state?["battery_idle_seconds"] as? Int, 10800)
        XCTAssertEqual(state?["last_power_source"] as? String, "Battery Power")
    }

    func testAuthenticationCancellationLeavesUserSettingsUntouched() async {
        let runner = RecordingRunner { $0.executable == "/usr/bin/sudo" || $0.executable == "/usr/bin/osascript" }
        do { try await ProfileApplier(runner: runner).apply(.publicMode); XCTFail("Expected cancellation") }
        catch {
            XCTAssertFalse(runner.commands.contains { $0.executable == "/usr/bin/defaults" })
            XCTAssertFalse(runner.commands.contains { $0.executable == "/bin/launchctl" })
        }
    }

    func testAuthenticationFallbackAndSystemFailure() async throws {
        let fallback = RecordingRunner { $0.executable == "/usr/bin/sudo" }
        try await ProfileApplier(runner: fallback).apply(.publicMode)
        XCTAssertTrue(fallback.commands.contains { $0.executable == "/usr/bin/osascript" })
        let systemFailure = RecordingRunner { $0.arguments.contains("-c") }
        do { try await ProfileApplier(runner: systemFailure).apply(.publicMode); XCTFail("Expected system error") }
        catch { XCTAssertFalse(systemFailure.commands.contains { $0.executable == "/usr/bin/osascript" }) }
        let preferenceFailure = RecordingRunner { $0.executable == "/usr/bin/defaults" }
        do { try await ProfileApplier(runner: preferenceFailure).apply(.publicMode); XCTFail("Expected preference error") }
        catch { XCTAssertTrue(preferenceFailure.commands.contains { $0.executable == "/usr/bin/defaults" }) }
    }
}
