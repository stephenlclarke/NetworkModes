import Foundation

public actor ProfileApplier {
    private let runner: any SystemCommandRunning
    private let home: URL
    private let userID: UInt32

    public init(runner: any SystemCommandRunning = CommandRunner(),
                home: URL = FileManager.default.homeDirectoryForCurrentUser, userID: UInt32 = getuid()) {
        self.runner = runner
        self.home = home
        self.userID = userID
    }

    public func apply(_ settings: SecuritySettings) throws {
        let plan = try CommandPlan(settings: settings)
        let rule = home.appendingPathComponent("Library/LaunchAgents/local.power-screen.plist")
        if plan.usePowerRule && !FileManager.default.fileExists(atPath: rule.path) {
            throw ModeError.commandFailed("The saved stay-awake rule is missing. Turn that option off or restore its LaunchAgent.")
        }
        try runAdministrator(plan.privilegedScript)
        let label = "gui/\(userID)/local.power-screen"
        _ = try runner.checked(SystemCommand("/bin/launchctl", ["disable", label]))
        _ = try runner.run(SystemCommand("/bin/launchctl", ["bootout", label]))
        for command in plan.userPreferences {
            let result = try runner.run(command)
            let missing = command.arguments.first == "delete" && result.output.contains("does not exist")
            guard result.status == 0 || missing else { throw ModeError.commandFailed(result.output) }
        }
        if plan.usePowerRule {
            let state = home.appendingPathComponent("Library/Application Support/Power Screen Settings/state.json")
            let data = try JSONSerialization.data(withJSONObject: [
                "battery_idle_seconds": settings.screenSaverSeconds,
                "last_power_source": "Battery Power",
            ])
            try data.write(to: state, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: state.path)
            _ = try runner.checked(SystemCommand("/bin/launchctl", ["enable", label]))
            _ = try runner.checked(SystemCommand("/bin/launchctl", ["bootstrap", "gui/\(userID)", rule.path]))
            _ = try runner.checked(SystemCommand("/bin/launchctl", ["kickstart", label]))
        }
    }

    private func runAdministrator(_ script: String) throws {
        let preflight = try runner.run(SystemCommand("/usr/bin/sudo", ["-n", "/usr/bin/true"]))
        if preflight.status == 0 {
            _ = try runner.checked(SystemCommand("/usr/bin/sudo", ["-n", "/bin/sh", "-c", script]))
            return
        }
        // A normal macOS administrator prompt is used when sudo is not already authorised.
        let escaped = script.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        let appleScript = "do shell script \"\(escaped)\" with administrator privileges"
        let authenticated = try runner.run(SystemCommand("/usr/bin/osascript", ["-e", appleScript]))
        guard authenticated.status == 0 else {
            throw ModeError.commandFailed("The change was not completed. Approve the administrator request, or cancel and keep the current settings.")
        }
    }
}
