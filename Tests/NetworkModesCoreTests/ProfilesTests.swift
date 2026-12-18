import XCTest
@testable import NetworkModesCore

final class ProfilesTests: XCTestCase {
    func testCreateRenameDuplicateDeleteAndRecover() throws {
        var home = SecuritySettings.publicMode
        home.blockIncoming = false
        home.powerDisplayMinutes = 0
        home.requirePassword = nil
        home.passwordDelaySeconds = nil
        home.powerRuleEnabled = true
        var library = ProfileLibrary(home: home, capturedAt: Date(timeIntervalSince1970: 0))
        let originalID = library.profiles[0].id
        var edited = library.profiles[0]
        edited.name = "  Trusted Home  "
        edited.settings.powerDisplayMinutes = 15
        try library.save(edited)
        XCTAssertEqual(library.profiles[0].name, "Trusted Home")
        let copy = try library.duplicate(originalID)
        XCTAssertNotEqual(copy.id, originalID)
        XCTAssertEqual(copy.name, "Trusted Home copy")
        XCTAssertEqual(copy.settings, edited.settings)
        let work = SecurityProfile(name: "Work", settings: .publicMode)
        try library.save(work)
        XCTAssertTrue(library.profiles.contains(work))
        try library.delete(originalID)
        XCTAssertEqual(library.originalHome, home)
        let recovered = library.recoverHome()
        XCTAssertEqual(recovered.settings, home)
        XCTAssertEqual(recovered.name, "Original Home")
        XCTAssertEqual(library.capturedAt, Date(timeIntervalSince1970: 0))
    }

    func testMissingProfilesAndInvalidNames() throws {
        var library = ProfileLibrary(home: .publicMode)
        XCTAssertThrowsError(try library.delete(UUID()))
        XCTAssertThrowsError(try library.duplicate(UUID()))
        for name in ["", "   ", String(repeating: "x", count: 61), "Home\nPublic", "Bad\u{0}"] {
            XCTAssertThrowsError(try library.save(SecurityProfile(name: name, settings: .publicMode)))
        }
        XCTAssertEqual(SecurityProfile(name: "Home", settings: .publicMode).menuName, "Home")
        let long = SecurityProfile(name: String(repeating: "x", count: 60), settings: .publicMode)
        XCTAssertEqual(long.menuName.count, 30)
        try library.save(long)
    }

    func testLibraryRoundTripAndPrivatePermissions() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = ProfileRepository(url: root.appendingPathComponent("private/profiles.json"))
        let library = ProfileLibrary(home: .publicMode)
        try repository.save(library)
        XCTAssertEqual(try repository.load(), library)
        let attributes = try FileManager.default.attributesOfItem(atPath: repository.url.path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertTrue(ProfileRepository().url.path.hasSuffix("NetworkModes/profiles.json"))
    }

    func testMalformedAndDuplicateProfilesAreRejected() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = ProfileRepository(url: root.appendingPathComponent("profiles.json"))
        try Data("not json".utf8).write(to: repository.url)
        XCTAssertThrowsError(try repository.load())
        var library = ProfileLibrary(home: .publicMode)
        library.profiles.append(library.profiles[0])
        try JSONEncoder().encode(library).write(to: repository.url)
        XCTAssertThrowsError(try repository.load())
        library.profiles = [SecurityProfile(name: "", settings: .publicMode)]
        XCTAssertThrowsError(try repository.save(library))
        try JSONEncoder().encode(library).write(to: repository.url)
        XCTAssertThrowsError(try repository.load())
    }

    func testImportAddsProfilesAndPreservesLocalSnapshotAndAssociations() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = ProfileRepository(url: root.appendingPathComponent("local/profiles.json"))
        let backup = root.appendingPathComponent("backup.json")
        let network = WiFiNetwork(name: "Home", securityType: 7)

        var home = SecuritySettings.publicMode
        home.requirePassword = nil
        home.passwordDelaySeconds = nil
        var local = ProfileLibrary(home: home, capturedAt: Date(timeIntervalSince1970: 100))
        let homeID = local.profiles[0].id
        try local.associate(network, with: homeID)
        try repository.save(local)

        var archive = ProfileLibrary(home: .publicMode, capturedAt: Date(timeIntervalSince1970: 200))
        // The same ID can have different settings in an earlier backup or another copy.
        archive.profiles = [SecurityProfile(id: homeID, name: "Work", settings: .publicMode)]
        try archive.associate(network, with: homeID)
        try repository.exportProfiles(archive, to: backup)
        let exported = try ProfileRepository(url: backup).load()
        XCTAssertEqual(exported.originalHome, archive.originalHome)
        XCTAssertTrue(exported.networkAssociations.isEmpty)

        let imported = try repository.importProfiles(from: backup)
        XCTAssertEqual(imported.added, 1)
        XCTAssertEqual(imported.library.originalHome, home)
        XCTAssertEqual(imported.library.capturedAt, local.capturedAt)
        XCTAssertEqual(imported.library.associatedProfile(for: network)?.id, homeID)
        XCTAssertEqual(imported.library.profiles.last?.name, "Work")
        XCTAssertNotEqual(imported.library.profiles.last?.id, homeID)
        XCTAssertEqual(try repository.importProfiles(from: backup).added, 0)
        XCTAssertEqual(try repository.load(), imported.library)

        XCTAssertThrowsError(try repository.exportProfiles(local, to: repository.url))
        XCTAssertThrowsError(try repository.save(archive))
        XCTAssertEqual(try repository.load(), imported.library)
    }

    func testImportRestoresLegacyBackupAndDoesNotReplaceUnreadableLibrary() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let backup = ProfileRepository(url: root.appendingPathComponent("backup.json"))
        let library = ProfileLibrary(home: .publicMode)
        try backup.save(library)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: backup.url)) as? [String: Any])
        legacy.removeValue(forKey: "networkAssociations")
        try JSONSerialization.data(withJSONObject: legacy).write(to: backup.url)

        let destination = ProfileRepository(url: root.appendingPathComponent("restored.json"))
        XCTAssertEqual(try destination.importProfiles(from: backup.url).library, library)
        let broken = Data("Unreadable".utf8)
        try broken.write(to: destination.url)
        XCTAssertThrowsError(try destination.importProfiles(from: backup.url))
        XCTAssertEqual(try Data(contentsOf: destination.url), broken)
    }

    func testNetworkSuggestionsFollowAssociationsAndHandleDeletion() throws {
        var home = SecuritySettings.publicMode
        home.blockIncoming = false
        var library = ProfileLibrary(home: home)
        let homeID = library.profiles[0].id
        let publicID = library.profiles[1].id
        let secure = WiFiNetwork(name: "Example", securityType: 7, bssid: "02:00:00:00:AA:01")
        let other = WiFiNetwork(name: "Example", securityType: 7, bssid: "02:00:00:00:aa:02")
        let third = WiFiNetwork(name: "Office", securityType: 4, bssid: "02:00:00:00:aa:03")
        let legacy = WiFiNetwork(name: "Example", securityType: 7)
        XCTAssertEqual(library.suggestedProfile(for: secure)?.id, publicID)
        XCTAssertThrowsError(try library.associate(secure, with: UUID()))
        try library.associate(legacy, with: homeID)
        XCTAssertEqual(library.suggestedProfile(for: legacy)?.id, publicID)
        XCTAssertNil(library.unfamiliarNetworkProfile(for: legacy))
        XCTAssertEqual(library.unfamiliarNetworkProfile(for: secure)?.id, publicID)
        XCTAssertEqual(library.suggestedProfile(for: secure)?.id, publicID)
        try library.associate(secure, with: homeID)
        try library.associate(third, with: homeID)
        try library.associate(other, with: publicID)
        XCTAssertEqual(library.suggestedProfile(for: secure)?.id, homeID)
        XCTAssertNil(library.unfamiliarNetworkProfile(for: secure))
        XCTAssertEqual(library.suggestedProfile(for: other)?.id, publicID)
        XCTAssertEqual(library.suggestedProfile(for: third)?.id, homeID)
        XCTAssertEqual(secure.bssid, "02:00:00:00:aa:01")
        try library.associate(secure, with: nil)
        XCTAssertNil(library.associatedProfile(for: secure))
        try library.associate(secure, with: homeID)
        try library.delete(homeID)
        XCTAssertEqual(library.networkAssociations.map(\.network), [other])
        try library.delete(publicID)
        XCTAssertNil(library.suggestedProfile(for: other))
    }
}
