import Foundation

public struct WiFiReading: Codable, Equatable, Sendable {
    public var network: WiFiNetwork
    public var signal: Int?
    public var noise: Int?
    public var channel: Int?
    public var band: String?
    public var channelWidth: Int?
    public var countryCode: String?
    public var securityModes: [String]?
    public var wiFiStandards: [String]?
    public var beaconInterval: Int?
    public var isAdHoc: Bool?
    public var informationElements: Data?
    public var transmitRate: Double?
    public var activeSecurity: String?
    public var activeStandard: String?
    public var interfaceName: String?

    public init(network: WiFiNetwork) { self.network = network }

    mutating func update(from reading: Self) {
        if !reading.network.name.isEmpty { network = reading.network }
        signal = reading.signal ?? signal
        noise = reading.noise ?? noise
        channel = reading.channel ?? channel
        band = reading.band ?? band
        channelWidth = reading.channelWidth ?? channelWidth
        countryCode = reading.countryCode ?? countryCode
        securityModes = reading.securityModes ?? securityModes
        wiFiStandards = reading.wiFiStandards ?? wiFiStandards
        beaconInterval = reading.beaconInterval ?? beaconInterval
        isAdHoc = reading.isAdHoc ?? isAdHoc
        informationElements = reading.informationElements ?? informationElements
        transmitRate = reading.transmitRate ?? transmitRate
        activeSecurity = reading.activeSecurity ?? activeSecurity
        activeStandard = reading.activeStandard ?? activeStandard
        interfaceName = reading.interfaceName ?? interfaceName
    }
}

public struct WiFiRecord: Codable, Equatable, Identifiable, Sendable {
    public fileprivate(set) var reading: WiFiReading
    public let firstSeen: Date
    public fileprivate(set) var lastSeen: Date
    public fileprivate(set) var lastConnected: Date?
    public fileprivate(set) var location: NetworkLocation?
    public var id: WiFiNetwork { reading.network }
}

public struct NetworkCatalogue: Codable, Equatable, Sendable {
    public private(set) var records: [WiFiRecord] = []

    public init() {}

    public mutating func record(_ readings: [WiFiReading], at date: Date, connected: Bool) {
        var byNetwork = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for reading in readings where reading.network.bssid != nil {
            var item = byNetwork[reading.network] ?? WiFiRecord(
                reading: reading, firstSeen: date, lastSeen: date
            )
            if date >= item.lastSeen {
                item.reading.update(from: reading)
                item.lastSeen = date
            }
            if connected { item.lastConnected = max(item.lastConnected ?? date, date) }
            byNetwork[reading.network] = item
        }
        records = byNetwork.values.sorted { ($0.id.name, $0.id.bssid ?? "") < ($1.id.name, $1.id.bssid ?? "") }
    }

    public mutating func setLocation(_ location: NetworkLocation?, for networks: Set<WiFiNetwork>) {
        guard location?.isValid != false else { return }
        for index in records.indices where networks.contains(records[index].id) {
            if let location, let previous = records[index].location, previous.capturedAt > location.capturedAt { continue }
            records[index].location = location
        }
    }

    public mutating func forget(_ network: WiFiNetwork) {
        records.removeAll { $0.id == network }
    }
}

public struct NetworkCatalogueRepository: Sendable {
    private let url: URL

    public init(url: URL = ProfileRepository().url.deletingLastPathComponent().appendingPathComponent("networks.json")) {
        self.url = url
    }

    public func load() throws -> NetworkCatalogue {
        guard FileManager.default.fileExists(atPath: url.path) else { return NetworkCatalogue() }
        let catalogue = try JSONDecoder().decode(NetworkCatalogue.self, from: Data(contentsOf: url))
        guard Set(catalogue.records.map(\.id)).count == catalogue.records.count,
              catalogue.records.allSatisfy({ $0.id.bssid != nil && $0.location?.isValid != false })
        else { throw ModeError.unreadableSetting("the saved Wi-Fi observations") }
        return catalogue
    }

    public func save(_ catalogue: NetworkCatalogue) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try writePrivateFile(encoder.encode(catalogue), to: url, replace: true)
    }
}
