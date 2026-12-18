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
}
