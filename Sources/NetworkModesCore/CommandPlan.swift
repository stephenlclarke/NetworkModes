import Foundation

public struct SystemCommand: Equatable, Sendable {
    public let executable: String
    public let arguments: [String]

    public init(_ executable: String, _ arguments: [String]) {
        self.executable = executable
        self.arguments = arguments
    }

    public var shell: String { ([executable] + arguments).map(Self.quote).joined(separator: " ") }

    public static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

public struct CommandPlan: Sendable {
    public let privileged: [SystemCommand]
    public let userPreferences: [SystemCommand]
    public let usePowerRule: Bool

    public init(settings: SecuritySettings) throws {
        let value = try settings.validated()
        let firewall = "/usr/libexec/ApplicationFirewall/socketfilterfw"
        privileged = [
            SystemCommand(firewall, ["--setglobalstate", "on"]),
            SystemCommand(firewall, ["--setblockall", value.blockIncoming ? "on" : "off"]),
            SystemCommand(firewall, ["--setstealthmode", value.stealthMode ? "on" : "off"]),
            SystemCommand(firewall, ["--setglobalstate", value.firewallEnabled ? "on" : "off"]),
            SystemCommand("/usr/bin/pmset", ["-b", "displaysleep", String(value.batteryDisplayMinutes)]),
            SystemCommand("/usr/bin/pmset", ["-c", "displaysleep", String(value.powerDisplayMinutes)]),
        ]
        var preferences = [SystemCommand("/usr/bin/defaults", [
            "-currentHost", "write", "com.apple.screensaver", "idleTime", "-int", String(value.screenSaverSeconds),
        ])]
        for (key, number) in [("askForPassword", value.requirePassword),
                              ("askForPasswordDelay", value.passwordDelaySeconds)] {
            if let number {
                preferences.append(SystemCommand("/usr/bin/defaults", [
                    "write", "com.apple.screensaver", key, "-int", String(number),
                ]))
            } else {
                preferences.append(SystemCommand("/usr/bin/defaults", ["delete", "com.apple.screensaver", key]))
            }
        }
        userPreferences = preferences
        usePowerRule = value.powerRuleEnabled
    }

    public var privilegedScript: String {
        "set -eu\n" + privileged.map(\.shell).joined(separator: "\n")
    }
}
