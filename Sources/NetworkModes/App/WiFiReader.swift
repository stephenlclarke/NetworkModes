import CoreWLAN
import NetworkModesCore

enum WiFiReader {
    private static let securityLabels = [
        0: "Open", 1: "WEP", 2: "WPA Personal", 3: "WPA/WPA2 Personal", 4: "WPA2 Personal",
        5: "Personal", 6: "Dynamic WEP", 7: "WPA Enterprise", 8: "WPA/WPA2 Enterprise",
        9: "WPA2 Enterprise", 10: "Enterprise", 11: "WPA3 Personal", 12: "WPA3 Enterprise",
        13: "WPA2/WPA3 Personal", 14: "Enhanced Open", 15: "Enhanced Open transition",
    ]
    private static let standards = [1: "802.11a", 2: "802.11b", 3: "802.11g", 4: "802.11n",
                                    5: "802.11ac", 6: "802.11ax", 7: "802.11be"]

    static func scan() throws -> [WiFiReading] {
        guard let interface = CWWiFiClient.shared().interface(), interface.powerOn() else {
            throw ModeError.commandFailed("Turn on Wi-Fi to scan for nearby access points.")
        }
        return try interface.scanForNetworks(withName: nil, includeHidden: true).map { found in
            let modes = securityLabels.keys.sorted().filter { raw in
                CWSecurity(rawValue: raw).map { found.supportsSecurity($0) } ?? false
            }
            let network = WiFiNetwork(name: cleanName(found.ssid), securityType: modes.first ?? -1,
                                      bssid: found.bssid)
            var reading = WiFiReading(network: network)
            reading.signal = measured(found.rssiValue)
            reading.noise = measured(found.noiseMeasurement)
            setChannel(found.wlanChannel, in: &reading)
            reading.countryCode = found.countryCode
            if !modes.isEmpty { reading.securityModes = modes.compactMap { securityLabels[$0] } }
            let supported = standards.keys.sorted().compactMap { raw -> String? in
                guard let mode = CWPHYMode(rawValue: raw), found.supportsPHYMode(mode) else { return nil }
                return standards[raw]
            }
            if !supported.isEmpty { reading.wiFiStandards = supported }
            reading.beaconInterval = found.beaconInterval > 0 ? found.beaconInterval : nil
            reading.isAdHoc = found.ibss
            reading.informationElements = found.informationElementData
            return reading
        }
    }

    static func connected(_ interface: CWInterface) -> WiFiReading? {
        guard let ssid = interface.ssid(), !ssid.isEmpty else { return nil }
        let address = interface.bssid()
        let security = interface.security()
        var reading = WiFiReading(network: WiFiNetwork(name: cleanName(ssid), securityType: security.rawValue,
                                                       bssid: address))
        reading.signal = measured(interface.rssiValue())
        reading.noise = measured(interface.noiseMeasurement())
        setChannel(interface.wlanChannel(), in: &reading)
        reading.countryCode = interface.countryCode()
        reading.activeSecurity = securityLabels[security.rawValue]
        let rate = interface.transmitRate()
        reading.transmitRate = rate.isFinite && rate > 0 ? rate : nil
        reading.activeStandard = standards[interface.activePHYMode().rawValue]
        reading.interfaceName = interface.interfaceName
        guard interface.ssid() == ssid, interface.bssid() == address else { return nil }
        return reading
    }

    private static func setChannel(_ channel: CWChannel?, in reading: inout WiFiReading) {
        guard let channel else { return }
        reading.channel = channel.channelNumber
        reading.band = [1: "2.4 GHz", 2: "5 GHz", 3: "6 GHz"][channel.channelBand.rawValue]
        reading.channelWidth = [1: 20, 2: 40, 3: 80, 4: 160][channel.channelWidth.rawValue]
    }

    private static func measured(_ value: Int) -> Int? { value < 0 ? value : nil }

    private static func cleanName(_ value: String?) -> String {
        (value ?? "").components(separatedBy: .controlCharacters).joined(separator: " ")
    }
}
