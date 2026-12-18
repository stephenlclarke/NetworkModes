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

    public init(home: SecuritySettings, capturedAt: Date = Date()) {
        profiles = [SecurityProfile(name: "Home", settings: home),
                    SecurityProfile(name: "Public", settings: .publicMode)]
        originalHome = home
        self.capturedAt = capturedAt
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
}

public struct ProfileRepository: Sendable {
    public let url: URL

    public init(url: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/NetworkModes/profiles.json")) {
        self.url = url
    }

    public func load() throws -> ProfileLibrary {
        let library = try JSONDecoder().decode(ProfileLibrary.self, from: Data(contentsOf: url))
        _ = try library.originalHome.validated()
        for profile in library.profiles { _ = try profile.validated() }
        guard Set(library.profiles.map(\.id)).count == library.profiles.count else {
            throw ModeError.invalidSettings
        }
        return library
    }

    public func save(_ library: ProfileLibrary) throws {
        _ = try library.originalHome.validated()
        for profile in library.profiles { _ = try profile.validated() }
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(library).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
