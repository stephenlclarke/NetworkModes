import Foundation

public struct LiveSettings: Sendable {
    public let settings: SecuritySettings
    public let onPower: Bool
    public let fileVaultOn: Bool
}

public struct SettingsReader: Sendable {
    private let runner: any SystemCommandRunning

    public init(runner: any SystemCommandRunning = CommandRunner()) { self.runner = runner }

    public static func displayTimeouts(_ output: String) throws -> (battery: Int, power: Int) {
        var section = ""
        var battery: Int?
        var power: Int?
        for line in output.components(separatedBy: .newlines) {
            if line == "Battery Power:" { section = "battery" }
            if line == "AC Power:" { section = "power" }
            let fields = line.split(whereSeparator: \.isWhitespace)
            if fields.first == "displaysleep", fields.count == 2, let value = Int(fields[1]) {
                if section == "battery" { battery = value }
                if section == "power" { power = value }
            }
        }
        guard let battery, let power else { throw ModeError.unreadableSetting("display timeouts") }
        return (battery, power)
    }

    public static func firewallFlag(_ output: String, enabled: String, disabled: String) throws -> Bool {
        if output.localizedCaseInsensitiveContains(enabled) { return true }
        if output.localizedCaseInsensitiveContains(disabled) { return false }
        throw ModeError.unreadableSetting("firewall status")
    }

    public static func firewallEnabled(_ output: String) throws -> Bool {
        if output.contains("State = 2") { return true }
        return try firewallFlag(output, enabled: "State = 1", disabled: "State = 0")
    }

    public func read() throws -> LiveSettings {
        let tool = "/usr/libexec/ApplicationFirewall/socketfilterfw"
        let global = try runner.checked(SystemCommand(tool, ["--getglobalstate"]))
        let block = try runner.checked(SystemCommand(tool, ["--getblockall"]))
        let stealth = try runner.checked(SystemCommand(tool, ["--getstealthmode"]))
        let displays = try Self.displayTimeouts(runner.checked(SystemCommand("/usr/bin/pmset", ["-g", "custom"])))
        let idle = try runner.checked(SystemCommand("/usr/bin/defaults", ["-currentHost", "read", "com.apple.screensaver", "idleTime"]))
        guard let seconds = Int(idle.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw ModeError.unreadableSetting("screen saver timer")
        }
        let label = "gui/\(getuid())/local.power-screen"
        let loaded = try runner.run(SystemCommand("/bin/launchctl", ["print", label])).status == 0
        let settings = SecuritySettings(
            firewallEnabled: try Self.firewallEnabled(global),
            blockIncoming: try Self.firewallFlag(block, enabled: "blocking all", disabled: "disabled"),
            stealthMode: try Self.firewallFlag(stealth, enabled: "is on", disabled: "is off"),
            displayMinutes: displays, screenSaverSeconds: seconds,
            password: (try preference("askForPassword"), try preference("askForPasswordDelay")),
            powerRuleEnabled: loaded
        )
        let source = try runner.checked(SystemCommand("/usr/bin/pmset", ["-g", "batt"]))
        let vault = try runner.checked(SystemCommand("/usr/bin/fdesetup", ["status"]))
        return LiveSettings(settings: settings, onPower: source.contains("'AC Power'"), fileVaultOn: vault.contains("On"))
    }

    private func preference(_ key: String) throws -> Int? {
        let domain = "com.apple.screensaver"
        let result = try runner.run(SystemCommand("/usr/bin/defaults", ["read", domain, key]))
        if result.isMissingDefault(domain: domain, key: key) { return nil }
        guard result.status == 0, let value = Int(result.output.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw ModeError.unreadableSetting(key)
        }
        return value
    }
}
