public enum ManagedSetting: String, Sendable {
    case firewall = "Firewall"
    case incomingConnections = "Block incoming connections"
    case stealthMode = "Stealth mode"
    case batteryDisplay = "Display on battery"
    case powerDisplay = "Display on power"
    case screenSaver = "Screen saver"
    case requirePassword = "Require password"
    case passwordDelay = "Password delay"
    case stayAwakeRule = "Existing stay-awake rule"
}

public struct SettingResult: Identifiable, Equatable, Sendable {
    public let setting: ManagedSetting
    public let expected: String
    public let actual: String?
    public var name: String { setting.rawValue }
    public var id: ManagedSetting { setting }

    public var status: String {
        guard let actual else { return "Unverified" }
        return expected == actual ? "Matches" : "Differs"
    }
}

extension SecuritySettings {
    public func results(comparedWith live: LiveSettings?) -> [SettingResult] {
        let target = expectedSettings(onPower: live?.onPower ?? false)
        let actual = live?.settings

        func compare<Value>(_ setting: ManagedSetting, _ value: KeyPath<Self, Value>, _ display: (Value) -> String) -> SettingResult {
            SettingResult(setting: setting, expected: display(target[keyPath: value]),
                          actual: actual.map { display($0[keyPath: value]) })
        }
        func onOff(_ value: Bool) -> String { value ? "On" : "Off" }
        func minutes(_ value: Int) -> String { value == 0 ? "Never" : "\(value) min" }
        func seconds(_ value: Int) -> String { value % 60 == 0 ? minutes(value / 60) : "\(value) s" }

        return [
            compare(.firewall, \.firewallEnabled, onOff),
            compare(.incomingConnections, \.blockIncoming, onOff),
            compare(.stealthMode, \.stealthMode, onOff),
            compare(.batteryDisplay, \.batteryDisplayMinutes, minutes),
            compare(.powerDisplay, \.powerDisplayMinutes, minutes),
            compare(.screenSaver, \.screenSaverSeconds, seconds),
            compare(.requirePassword, \.requirePassword) { $0.map { $0 == 1 ? "Yes" : "No" } ?? "macOS default" },
            compare(.passwordDelay, \.passwordDelaySeconds) {
                $0.map { $0 == 0 ? "Immediately" : seconds($0) } ?? "macOS default"
            },
            compare(.stayAwakeRule, \.powerRuleEnabled, onOff),
        ]
    }
}
