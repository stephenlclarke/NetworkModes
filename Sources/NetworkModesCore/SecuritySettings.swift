import Foundation

public struct SecuritySettings: Codable, Equatable, Sendable {
    public var firewallEnabled: Bool
    public var blockIncoming: Bool
    public var stealthMode: Bool
    public var batteryDisplayMinutes: Int
    public var powerDisplayMinutes: Int
    public var screenSaverSeconds: Int
    public var requirePassword: Int?
    public var passwordDelaySeconds: Int?
    public var powerRuleEnabled: Bool

    public init(
        firewallEnabled: Bool, blockIncoming: Bool, stealthMode: Bool,
        batteryDisplayMinutes: Int, powerDisplayMinutes: Int, screenSaverSeconds: Int,
        requirePassword: Int?, passwordDelaySeconds: Int?, powerRuleEnabled: Bool
    ) {
        self.firewallEnabled = firewallEnabled
        self.blockIncoming = blockIncoming
        self.stealthMode = stealthMode
        self.batteryDisplayMinutes = batteryDisplayMinutes
        self.powerDisplayMinutes = powerDisplayMinutes
        self.screenSaverSeconds = screenSaverSeconds
        self.requirePassword = requirePassword
        self.passwordDelaySeconds = passwordDelaySeconds
        self.powerRuleEnabled = powerRuleEnabled
    }

    public static let publicMode = SecuritySettings(
        firewallEnabled: true, blockIncoming: true, stealthMode: true,
        batteryDisplayMinutes: 5, powerDisplayMinutes: 5, screenSaverSeconds: 300,
        requirePassword: 1, passwordDelaySeconds: 0, powerRuleEnabled: false
    )

    public func validated() throws -> Self {
        guard (0...180).contains(batteryDisplayMinutes),
              (0...180).contains(powerDisplayMinutes),
              (0...86400).contains(screenSaverSeconds),
              requirePassword == nil || requirePassword == 0 || requirePassword == 1,
              passwordDelaySeconds == nil || (0...86400).contains(passwordDelaySeconds!),
              firewallEnabled || (!blockIncoming && !stealthMode)
        else { throw ModeError.invalidSettings }
        return self
    }

    public func matches(_ actual: Self, onPower: Bool) -> Bool {
        var expected = self
        if powerRuleEnabled && onPower { expected.screenSaverSeconds = 0 }
        return expected == actual
    }

    public var protectionSummary: String {
        if !firewallEnabled { return "Firewall off" }
        return blockIncoming ? "Incoming connections blocked" : "Saved app rules allowed"
    }

    public var isPublicSafe: Bool {
        firewallEnabled && blockIncoming && stealthMode && !powerRuleEnabled &&
        (1...5).contains(batteryDisplayMinutes) && (1...5).contains(powerDisplayMinutes) &&
        (1...300).contains(screenSaverSeconds) && requirePassword == 1 && passwordDelaySeconds == 0
    }
}

public enum ModeError: LocalizedError, Equatable {
    case invalidSettings
    case invalidName
    case missingProfile
    case noHomeSnapshot
    case unreadableSetting(String)
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidSettings: "Check the firewall options and timeout values."
        case .invalidName: "Enter a profile name from 1 to 60 characters."
        case .missingProfile: "That profile no longer exists."
        case .noHomeSnapshot: "Save your current settings before switching profiles."
        case let .unreadableSetting(name): "Could not read \(name). No settings were changed."
        case let .commandFailed(message): message
        }
    }
}
