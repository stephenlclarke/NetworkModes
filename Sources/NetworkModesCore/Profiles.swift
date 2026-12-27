import Foundation

public struct SecurityProfile: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var settings: SecuritySettings
    public var icon: ProfileIcon

    public init(id: UUID = UUID(), name: String, settings: SecuritySettings, icon: ProfileIcon? = nil) {
        self.id = id
        self.name = name
        self.settings = settings
        self.icon = icon ?? (settings.blockIncoming ? .publicMode : .home)
    }

    private enum CodingKeys: String, CodingKey { case id, name, settings, icon }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        settings = try container.decode(SecuritySettings.self, forKey: .settings)
        icon = try container.decodeIfPresent(ProfileIcon.self, forKey: .icon) ?? (settings.blockIncoming ? .publicMode : .home)
        // Older versions allowed two characters. Keep those profiles readable.
        if icon.character.count == 2,
           let first = icon.character.first(where: { !$0.isWhitespace }) {
            icon.character = String(first)
        }
    }

    public func validated() throws -> Self {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 60,
              !trimmed.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
        else { throw ModeError.invalidName }
        var result = self
        result.name = trimmed
        result.settings = try settings.validated()
        result.icon = try icon.validated()
        return result
    }

    public var menuName: String {
        name.count <= 30 ? name : String(name.prefix(27)) + "..."
    }
}

public struct ProfileLibrary: Codable, Equatable, Sendable {
    public var profiles: [SecurityProfile]
    public let originalHome: SecuritySettings
    public let capturedAt: Date
    public private(set) var networkAssociations: [NetworkAssociation]

    public init(home: SecuritySettings, capturedAt: Date = Date()) {
        profiles = [SecurityProfile(name: "Home", settings: home),
                    SecurityProfile(name: "Public", settings: .publicMode)]
        originalHome = home
        self.capturedAt = capturedAt
        networkAssociations = []
    }

    private enum CodingKeys: String, CodingKey { case profiles, originalHome, capturedAt, networkAssociations }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profiles = try container.decode([SecurityProfile].self, forKey: .profiles)
        originalHome = try container.decode(SecuritySettings.self, forKey: .originalHome)
        capturedAt = try container.decode(Date.self, forKey: .capturedAt)
        networkAssociations = try container.decodeIfPresent([NetworkAssociation].self, forKey: .networkAssociations) ?? []
    }

    public mutating func save(_ profile: SecurityProfile) throws {
        let value = try profile.validated()
        if let index = profiles.firstIndex(where: { $0.id == value.id }) {
            profiles[index] = value
        } else {
            profiles.append(value)
        }
    }

    public mutating func delete(_ id: UUID) throws {
        guard profiles.contains(where: { $0.id == id }) else { throw ModeError.missingProfile }
        profiles.removeAll { $0.id == id }
        networkAssociations.removeAll { $0.profileID == id }
    }

    public mutating func duplicate(_ id: UUID) throws -> SecurityProfile {
        guard let original = profiles.first(where: { $0.id == id }) else { throw ModeError.missingProfile }
        let copy = SecurityProfile(name: String(original.name.prefix(53)) + " copy", settings: original.settings, icon: original.icon)
        try save(copy)
        return copy
    }

    public mutating func recoverHome() -> SecurityProfile {
        let recovered = SecurityProfile(name: "Original Home", settings: originalHome)
        profiles.append(recovered)
        return recovered
    }

    public func association(for network: WiFiNetwork) -> NetworkAssociation? {
        networkAssociations.first { $0.network == network }
    }

    public func associatedProfile(for network: WiFiNetwork) -> SecurityProfile? {
        let id = association(for: network)?.profileID
        return profiles.first { $0.id == id }
    }

    public func preferredProfile(for network: WiFiNetwork) -> SecurityProfile? {
        guard network.bssid != nil, let association = association(for: network), association.observed != true
        else { return nil }
        return profiles.first { $0.id == association.profileID }
    }

    public func suggestedProfile(for network: WiFiNetwork) -> SecurityProfile? {
        preferredProfile(for: network) ?? publicProfile
    }

    public var publicProfile: SecurityProfile? {
        profiles.first { $0.name == "Public" && $0.settings.isPublicSafe } ??
        profiles.first { $0.settings.isPublicSafe }
    }

    public func unfamiliarNetworkProfile(for network: WiFiNetwork) -> SecurityProfile? {
        guard network.bssid != nil, preferredProfile(for: network) == nil else { return nil }
        return publicProfile
    }

    public func automaticProfile(for network: WiFiNetwork, location: NetworkLocation, at time: Date) -> SecurityProfile? {
        guard !network.name.isEmpty, (0..<Int.max).contains(network.securityType),
              let association = association(for: network), association.network.matchesAccessPoint(network),
              let reference = association.switchLocation, location.isNear(reference, at: time)
        else { return nil }
        return preferredProfile(for: network)
    }

    @discardableResult
    public mutating func associate(_ network: WiFiNetwork, with profileID: UUID?, observed: Bool = false) throws -> Bool {
        let existing = association(for: network)
        if observed {
            guard network.bssid != nil, existing == nil, profileID != nil else { return false }
        } else if existing?.profileID == profileID && existing?.observed != true,
                  existing == nil || existing?.network.matchesAccessPoint(network) == true || network.bssid == nil {
            return false
        }
        if let profileID, !profiles.contains(where: { $0.id == profileID }) {
            throw ModeError.missingProfile
        }
        networkAssociations.removeAll { $0.network == network }
        if let profileID {
            networkAssociations.append(NetworkAssociation(network: network, profileID: profileID,
                                                          observed: observed ? true : nil, switchLocation: nil))
        }
        return true
    }

    public mutating func setSwitchLocation(_ location: NetworkLocation?, for network: WiFiNetwork, at time: Date) throws {
        guard !network.name.isEmpty, (0..<Int.max).contains(network.securityType),
              let index = networkAssociations.firstIndex(where: {
            $0.observed != true && $0.network.matchesAccessPoint(network)
        }), location?.isRecentAndAccurate(at: time) != false else { throw ModeError.invalidSettings }
        let existing = networkAssociations[index]
        networkAssociations[index] = NetworkAssociation(network: existing.network, profileID: existing.profileID,
                                                        observed: existing.observed, switchLocation: location)
    }

    fileprivate var portableCopy: Self {
        var copy = self
        copy.networkAssociations = []
        return copy
    }

    fileprivate mutating func mergeProfiles(from archive: Self) throws -> Int {
        var added = 0
        for profile in archive.profiles {
            let matches = profiles.filter { $0.name == profile.name && $0.settings == profile.settings && $0.icon == profile.icon }
            guard matches.isEmpty else { continue }
            let id = profiles.contains { $0.id == profile.id } ? UUID() : profile.id
            try save(SecurityProfile(id: id, name: profile.name, settings: profile.settings, icon: profile.icon))
            added += 1
        }
        return added
    }

    fileprivate func validated() throws -> Self {
        _ = try originalHome.validated()
        for profile in profiles { _ = try profile.validated() }
        let ids = Set(profiles.map(\.id))
        guard ids.count == profiles.count,
              Set(networkAssociations.map(\.network)).count == networkAssociations.count,
              networkAssociations.allSatisfy({ ids.contains($0.profileID) })
        else { throw ModeError.invalidSettings }
        return self
    }
}

public struct ProfileRepository: Sendable {
    public let url: URL

    public init(url: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/NetworkModes/profiles.json")) {
        self.url = url
    }

    public func load() throws -> ProfileLibrary {
        try JSONDecoder().decode(ProfileLibrary.self, from: Data(contentsOf: url)).validated()
    }

    public func save(_ library: ProfileLibrary) throws {
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        let exists = FileManager.default.fileExists(atPath: url.path)
        if exists {
            let current = try load()
            guard current.originalHome == library.originalHome, current.capturedAt == library.capturedAt
            else { throw ModeError.commandFailed("The saved original Home snapshot cannot be replaced.") }
        }
        try write(library, to: url, replace: exists)
    }

    public func exportProfiles(_ library: ProfileLibrary, to destination: URL) throws {
        let activePath = url.standardizedFileURL.resolvingSymlinksInPath().path
        let exportPath = destination.standardizedFileURL.resolvingSymlinksInPath().path
        guard activePath.compare(exportPath, options: .caseInsensitive) != .orderedSame
        else { throw ModeError.commandFailed("Choose a different location from the active profile library.") }
        try write(library.portableCopy, to: destination, replace: true)
    }

    public func importProfiles(from source: URL) throws -> (library: ProfileLibrary, added: Int) {
        let archive = try ProfileRepository(url: source).load()
        let result: (library: ProfileLibrary, added: Int)
        if FileManager.default.fileExists(atPath: url.path) {
            var current = try load()
            let added = try current.mergeProfiles(from: archive)
            guard added > 0 else { return (current, 0) }
            result = (current, added)
        } else {
            result = (archive.portableCopy, archive.profiles.count)
        }
        try save(result.library)
        return result
    }

    private func write(_ library: ProfileLibrary, to destination: URL, replace: Bool) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(library.validated())
        try writePrivateFile(data, to: destination, replace: replace)
    }
}

func writePrivateFile(_ data: Data, to destination: URL, replace: Bool) throws {
    let files = FileManager.default
    let staging = try files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                appropriateFor: destination, create: true)
    defer { try? files.removeItem(at: staging) }
    let temporary = staging.appendingPathComponent(destination.lastPathComponent)
    try data.write(to: temporary)
    try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temporary.path)
    // Exclusive creation preserves the first snapshot if two captures race.
    let flags = replace ? 0 : UInt32(RENAME_EXCL)
    guard renamex_np(temporary.path, destination.path, flags) == 0
    else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
}
