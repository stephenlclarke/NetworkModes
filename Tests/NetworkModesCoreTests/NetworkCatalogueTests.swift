import XCTest
@testable import NetworkModesCore

final class NetworkCatalogueTests: XCTestCase {
    func testSameNameAccessPointsKeepSeparateReadingsAndLocations() throws {
        let first = WiFiNetwork(name: "Guest", securityType: 4, bssid: "02:00:00:00:aa:01")
        let second = WiFiNetwork(name: "Guest", securityType: 4, bssid: "02:00:00:00:aa:02")
        let invalid = WiFiNetwork(name: "Guest", securityType: 4, bssid: "not available")
        let start = Date(timeIntervalSince1970: 100)
        let later = start.addingTimeInterval(40)
        let newest = later.addingTimeInterval(20)
        let fix = NetworkLocation(latitude: 51, longitude: 0, accuracyMetres: 15, capturedAt: later)
        var earlierReading = WiFiReading(network: first)
        earlierReading.channel = 44
        earlierReading.signal = -71
        earlierReading.countryCode = "GB"
        var catalogue = NetworkCatalogue()
        catalogue.record([earlierReading, WiFiReading(network: second), WiFiReading(network: invalid)],
                         at: start, connected: false)
        catalogue.setLocation(fix, for: [first])

        let negotiated = WiFiNetwork(name: "Guest", securityType: 11, bssid: "02:00:00:00:AA:01")
        var joined = WiFiReading(network: negotiated)
        joined.signal = -50
        joined.activeSecurity = "WPA3 Personal"
        catalogue.record([joined], at: later, connected: true)
        catalogue.record([earlierReading], at: start, connected: false)
        catalogue.record([WiFiReading(network: WiFiNetwork(name: "", securityType: -1, bssid: first.bssid))],
                         at: newest, connected: false)
        XCTAssertEqual(catalogue.records.count, 2)
        let saved = try XCTUnwrap(catalogue.records.first { $0.id == first })
        XCTAssertEqual(saved.id.name, "Guest")
        XCTAssertEqual(saved.reading.signal, -50)
        XCTAssertEqual(saved.reading.channel, 44)
        XCTAssertEqual(saved.firstSeen, start)
        XCTAssertEqual(saved.lastSeen, newest)
        XCTAssertEqual(saved.lastConnected, later)
        XCTAssertEqual(saved.location, fix)
        XCTAssertNil(catalogue.records.first { $0.id == second }?.location)

        catalogue.setLocation(NetworkLocation(latitude: 200, longitude: 0, accuracyMetres: 0,
                                              capturedAt: newest), for: [first, second])
        catalogue.setLocation(NetworkLocation(latitude: 50, longitude: 0, accuracyMetres: 15,
                                              capturedAt: start), for: [first])
        XCTAssertEqual(catalogue.records.first { $0.id == first }?.location, fix)
        catalogue.setLocation(nil, for: [first])
        catalogue.forget(second)
        XCTAssertNil(catalogue.records.first?.location)
        XCTAssertEqual(catalogue.records.count, 1)
    }

    func testCatalogueRoundTripsPrivately() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("networks.json")
        let repository = NetworkCatalogueRepository(url: url)
        var catalogue = try repository.load()
        let network = WiFiNetwork(name: "Test", securityType: 4, bssid: "02:00:00:00:aa:01")
        let when = Date(timeIntervalSince1970: 20)
        catalogue.record([WiFiReading(network: network)], at: when, connected: true)
        catalogue.setLocation(NetworkLocation(latitude: 52, longitude: 1, accuracyMetres: 20,
                                              capturedAt: when), for: [network])
        try repository.save(catalogue)
        XCTAssertEqual(try repository.load(), catalogue)
        let permissions = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(permissions?.intValue, 0o600)
    }
}
