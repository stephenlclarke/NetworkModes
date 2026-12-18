import Foundation

public struct WiFiNetwork: Codable, Hashable, Sendable {
    public let name: String
    public let securityType: Int
    public let bssid: String?

    public init(name: String, securityType: Int, bssid: String? = nil) {
        self.name = name
        self.securityType = securityType
        self.bssid = bssid.flatMap { address in
            let parts = address.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 6,
                  parts.allSatisfy({ $0.utf8.count == 2 && UInt8($0, radix: 16) != nil }),
                  address != "00:00:00:00:00:00"
            else { return nil }
            return address.lowercased()
        }
    }

    private enum CodingKeys: String, CodingKey { case name, securityType, bssid }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try fields.decode(String.self, forKey: .name),
                  securityType: try fields.decode(Int.self, forKey: .securityType),
                  bssid: try fields.decodeIfPresent(String.self, forKey: .bssid))
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        if let bssid = lhs.bssid { return bssid == rhs.bssid }
        return rhs.bssid == nil && lhs.name == rhs.name && lhs.securityType == rhs.securityType
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(bssid)
        if bssid == nil {
            hasher.combine(name)
            hasher.combine(securityType)
        }
    }
}

public struct NetworkAssociation: Codable, Equatable, Identifiable, Sendable {
    public let network: WiFiNetwork
    public let profileID: UUID
    public var id: WiFiNetwork { network }
}

public struct NetworkLocation: Codable, Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let accuracyMetres: Double
    public let capturedAt: Date

    public init(latitude: Double, longitude: Double, accuracyMetres: Double, capturedAt: Date) {
        self.latitude = latitude
        self.longitude = longitude
        self.accuracyMetres = accuracyMetres
        self.capturedAt = capturedAt
    }

    var isValid: Bool {
        (-90...90).contains(latitude) && (-180...180).contains(longitude) &&
        accuracyMetres.isFinite && accuracyMetres >= 0
    }
}
