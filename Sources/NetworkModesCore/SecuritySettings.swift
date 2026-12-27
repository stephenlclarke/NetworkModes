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
        displayMinutes: (battery: Int, power: Int), screenSaverSeconds: Int,
        password: (required: Int?, delaySeconds: Int?), powerRuleEnabled: Bool
    ) {
        self.firewallEnabled = firewallEnabled
        self.blockIncoming = blockIncoming
        self.stealthMode = stealthMode
        self.batteryDisplayMinutes = displayMinutes.battery
        self.powerDisplayMinutes = displayMinutes.power
        self.screenSaverSeconds = screenSaverSeconds
        self.requirePassword = password.required
        self.passwordDelaySeconds = password.delaySeconds
        self.powerRuleEnabled = powerRuleEnabled
    }

    public static let publicMode = SecuritySettings(
        firewallEnabled: true, blockIncoming: true, stealthMode: true,
        displayMinutes: (5, 5), screenSaverSeconds: 300,
        password: (1, 0), powerRuleEnabled: false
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
        expectedSettings(onPower: onPower) == actual
    }

    func expectedSettings(onPower: Bool) -> Self {
        var expected = self
        if powerRuleEnabled && onPower { expected.screenSaverSeconds = 0 }
        return expected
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
    case administratorApprovalRequired
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidSettings: "Check the firewall options and timeout values."
        case .invalidName: "Enter a profile name from 1 to 60 characters."
        case .missingProfile: "That profile no longer exists."
        case .noHomeSnapshot: "Save your current settings before switching profiles."
        case .administratorApprovalRequired: "Apply the suggested profile to authorise this switch."
        case let .unreadableSetting(name): "Could not read \(name). No settings were changed."
        case let .commandFailed(message): message
        }
    }
}
