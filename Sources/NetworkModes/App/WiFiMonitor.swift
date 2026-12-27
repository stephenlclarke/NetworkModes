import CoreLocation
import CoreWLAN
import Foundation
import Observation
import NetworkModesCore

@MainActor @Observable
final class WiFiMonitor: NSObject, CLLocationManagerDelegate, CWEventDelegate {
    private static let preference = "suggestProfilesForWiFi"
    private static let locationPreference = "recordWiFiObservationLocations"
    private let client = CWWiFiClient.shared()
    private let location = CLLocationManager()
    private var isMonitoring = false
    private var pendingLocations: [WiFiNetwork: Date] = [:]
    private var currentLocationRequest: (network: WiFiNetwork, started: Date)?
    private(set) var isEnabled = UserDefaults.standard.bool(forKey: preference)
    private(set) var recordsLocations = UserDefaults.standard.bool(forKey: locationPreference)
    private(set) var needsPermission = false
    private(set) var current: WiFiNetwork?
    private(set) var isScanning = false
    private(set) var scanMessage: String?
    private(set) var locationMessage: String?
    var onRead: (([WiFiReading], Date, Bool) -> Void)?
    var onLocate: ((NetworkLocation, Set<WiFiNetwork>) -> Void)?
    var onConnectionChange: ((WiFiNetwork?) -> Void)?
    var onCurrentLocation: ((WiFiNetwork, NetworkLocation?) -> Void)?

    override init() {
        super.init()
        location.delegate = self
        client.delegate = self
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.preference)
        if enabled && location.authorizationStatus == .notDetermined {
            location.requestWhenInUseAuthorization()
        }
        refresh()
    }

    func setRecordsLocations(_ enabled: Bool) {
        recordsLocations = enabled
        UserDefaults.standard.set(enabled, forKey: Self.locationPreference)
        if enabled { recordCurrent() }
        else { locationMessage = nil }
    }

    func refresh() {
        let authorised = location.authorizationStatus == .authorizedAlways
        let previous = current
        needsPermission = isEnabled && !authorised
        if isEnabled && authorised {
            if !isMonitoring {
                do {
                    try client.startMonitoringEvent(with: .ssidDidChange)
                    try client.startMonitoringEvent(with: .bssidDidChange)
                    try client.startMonitoringEvent(with: .linkDidChange)
                    isMonitoring = true
                } catch {
                    try? client.stopMonitoringAllEvents()
                }
            }
            let reading = readNetwork()
            current = reading?.network
            if let reading, connectionChanged(from: previous) { record([reading], connected: true) }
        } else {
            if isMonitoring { try? client.stopMonitoringAllEvents() }
            isMonitoring = false
            current = nil
        }
        if connectionChanged(from: previous) { onConnectionChange?(current) }
    }

    private func connectionChanged(from previous: WiFiNetwork?) -> Bool {
        previous != current || previous?.name != current?.name || previous?.securityType != current?.securityType
    }

    func requestCurrentLocation(for network: WiFiNetwork) {
        guard isEnabled, location.authorizationStatus == .authorizedAlways,
              current?.matchesAccessPoint(network) == true else { return }
        let needsRequest = currentLocationRequest == nil && pendingLocations.isEmpty
        currentLocationRequest = (network, Date())
        if needsRequest { location.requestLocation() }
    }

    func recordCurrent() {
        guard isEnabled, location.authorizationStatus == .authorizedAlways, let reading = readNetwork() else { return }
        record([reading], connected: true)
    }

    func scan() async {
        guard isEnabled, !needsPermission, !isScanning else { return }
        isScanning = true
        scanMessage = nil
        defer { isScanning = false }
        do {
            let readings = try await Task.detached(priority: .userInitiated) { try WiFiReader.scan() }.value
            guard isEnabled, location.authorizationStatus == .authorizedAlways else { return }
            let count = record(readings, connected: false)
            scanMessage = count == 0 ? "No nearby access points with an available BSSID." : "Detected \(count) access points."
        } catch { scanMessage = "Scan failed. \(error.localizedDescription)" }
    }

    private func readNetwork() -> WiFiReading? {
        guard let interface = client.interface() else { return nil }
        return WiFiReader.connected(interface)
    }

    @discardableResult
    private func record(_ readings: [WiFiReading], connected: Bool) -> Int {
        let accessPoints = readings.filter { $0.network.bssid != nil }
        guard !accessPoints.isEmpty else { return 0 }
        let time = Date()
        onRead?(accessPoints, time, connected)
        if recordsLocations {
            let needsRequest = pendingLocations.isEmpty && currentLocationRequest == nil
            for reading in accessPoints { pendingLocations[reading.network] = time }
            if needsRequest {
                locationMessage = "Reading observation location…"
                location.requestLocation()
            }
        }
        return Set(accessPoints.map(\.network)).count
    }

    private func finishLocation(_ fix: NetworkLocation?) {
        let currentRequest = currentLocationRequest
        currentLocationRequest = nil
        let requests = pendingLocations
        pendingLocations.removeAll()
        if let currentRequest, isEnabled, location.authorizationStatus == .authorizedAlways,
           current?.matchesAccessPoint(currentRequest.network) == true {
            let fresh = fix.flatMap { $0.capturedAt >= currentRequest.started ? $0 : nil }
            onCurrentLocation?(currentRequest.network, fresh)
        }
        guard isEnabled, recordsLocations, location.authorizationStatus == .authorizedAlways else {
            locationMessage = nil
            return
        }
        guard !requests.isEmpty else { return }
        guard let fix, !requests.isEmpty else {
            locationMessage = "Location unavailable. Scan again to retry."
            return
        }
        let networks = Set(requests.filter { abs(fix.capturedAt.timeIntervalSince($0.value)) <= 30 }.keys)
        guard !networks.isEmpty else {
            locationMessage = "The location fix arrived too late. Scan again to retry."
            return
        }
        onLocate?(fix, networks)
        locationMessage = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_: CLLocationManager) {
        Task { @MainActor in refresh() }
    }

    nonisolated func ssidDidChangeForWiFiInterface(withName _: String) {
        Task { @MainActor in refresh() }
    }

    nonisolated func linkDidChangeForWiFiInterface(withName _: String) {
        Task { @MainActor in refresh() }
    }

    nonisolated func bssidDidChangeForWiFiInterface(withName _: String) {
        Task { @MainActor in refresh() }
    }

    nonisolated func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let fix = locations.last.flatMap { sample -> NetworkLocation? in
            guard CLLocationCoordinate2DIsValid(sample.coordinate), sample.horizontalAccuracy >= 0 else { return nil }
            return NetworkLocation(latitude: sample.coordinate.latitude, longitude: sample.coordinate.longitude,
                                   accuracyMetres: sample.horizontalAccuracy, capturedAt: sample.timestamp)
        }
        Task { @MainActor in finishLocation(fix) }
    }

    nonisolated func locationManager(_: CLLocationManager, didFailWithError _: Error) {
        Task { @MainActor in finishLocation(nil) }
    }
}
