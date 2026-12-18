import Foundation
import Observation
import NetworkModesCore

struct SwitchReport {
    let id = UUID()
    let profile: SecurityProfile
    let live: LiveSettings?
    let issue: String?
    let recovery: SecuritySettings?
    var previous: LiveSettings? = nil

    var verified: Bool {
        live.map { profile.settings.matches($0.settings, onPower: $0.onPower) } ?? false
    }

    var summary: String {
        guard live != nil else { return "Settings could not be verified" }
        if !verified { return "Some settings differ" }
        return issue == nil ? "All settings match" : "Settings match, with an error"
    }
}

@Observable @MainActor
final class ProfileStore {
    var library: ProfileLibrary?
    var live: LiveSettings?
    var isBusy = false
    var errorMessage: String?
    private(set) var catalogueError: String?
    private(set) var catalogue: NetworkCatalogue?
    private(set) var lastSwitch: SwitchReport?
    let wiFi = WiFiMonitor()
    let reminder = NetworkReminder()
    private var lastAppliedID = UserDefaults.standard.string(forKey: "activeProfileID").flatMap(UUID.init(uuidString:))
    private let repository: ProfileRepository
    private let catalogueRepository: NetworkCatalogueRepository
    private let applier = ProfileApplier()
    @ObservationIgnored private var refreshGeneration = 0

    init(repository: ProfileRepository = ProfileRepository(),
         catalogueRepository: NetworkCatalogueRepository = NetworkCatalogueRepository()) {
        self.repository = repository
        self.catalogueRepository = catalogueRepository
        do {
            if FileManager.default.fileExists(atPath: repository.url.path) {
                library = try repository.load()
            }
        } catch { errorMessage = error.localizedDescription }
        do { catalogue = try catalogueRepository.load() }
        catch { catalogueError = error.localizedDescription }
        wiFi.onRead = { [weak self] readings, date, connected in
            self?.updateCatalogue { $0.record(readings, at: date, connected: connected) }
        }
        wiFi.onLocate = { [weak self] fix, networks in
            self?.updateCatalogue { $0.setLocation(fix, for: networks) }
        }
        wiFi.onConnectionChange = { [weak self] network in
            self?.reminder.clear()
            Task { @MainActor in
                await self?.refresh()
                await self?.offerReminder(for: network)
            }
        }
        wiFi.refresh()
    }

    var profiles: [SecurityProfile] { library?.profiles ?? [] }

    var suggestion: SecurityProfile? {
        guard let current = wiFi.current, let profile = library?.suggestedProfile(for: current),
              let live, !profile.settings.matches(live.settings, onPower: live.onPower)
        else { return nil }
        return profile
    }

    func setNetworkReminders(_ enabled: Bool) async {
        await reminder.setEnabled(enabled)
        if enabled { await offerReminder(for: wiFi.current) }
    }

    private func offerReminder(for network: WiFiNetwork?) async {
        guard !isBusy, let network, network == wiFi.current, let bssid = network.bssid,
              let profile = library?.unfamiliarNetworkProfile(for: network),
              let live, !profile.settings.matches(live.settings, onPower: live.onPower)
        else { return }
        await reminder.offer(bssid: bssid, profileID: profile.id)
    }

    func publicReminderProfile(bssid: String, profileID: UUID) -> (WiFiNetwork, SecurityProfile)? {
        wiFi.refresh()
        guard reminder.isEnabled, let network = wiFi.current, network.bssid == bssid,
              let profile = library?.unfamiliarNetworkProfile(for: network), profile.id == profileID
        else { return nil }
        return (network, profile)
    }

    var activeProfile: SecurityProfile? {
        guard let live else { return nil }
        if let preferred = profiles.first(where: { $0.id == lastAppliedID }),
           preferred.settings.matches(live.settings, onPower: live.onPower) { return preferred }
        return profiles.first { $0.settings.matches(live.settings, onPower: live.onPower) }
    }

    var statusTitle: String {
        if isBusy { return "Applying settings..." }
        if live == nil { return errorMessage == nil ? "Checking settings..." : "Status unavailable" }
        return activeProfile?.name ?? "Custom settings"
    }

    var menuStatusTitle: String {
        if isBusy || live == nil { return statusTitle }
        if let profile = activeProfile { return "\(profile.menuName) · Verified" }
        return "Settings differ"
    }

    var displayIcon: ProfileIcon {
        if !isBusy, let activeProfile { return activeProfile.icon }
        return ProfileIcon(symbol: "questionmark.shield", colour: IconColour(red: 0.5, green: 0.5, blue: 0.5))
    }

    func refresh() async {
        guard !isBusy else { return }
        refreshGeneration += 1
        let generation = refreshGeneration
        do {
            let current = try await Self.readLive()
            guard generation == refreshGeneration else { return }
            live = current
        } catch {
            guard generation == refreshGeneration else { return }
            errorMessage = error.localizedDescription
            live = nil
        }
    }

    private static func readLive() async throws -> LiveSettings {
        try await Task.detached { try SettingsReader().read() }.value
    }

    func captureHome() {
        guard library == nil, let live else { return }
        guard !FileManager.default.fileExists(atPath: repository.url.path) else {
            errorMessage = "The existing profile file could not be read. Restore it from a backup before saving a new snapshot."
            return
        }
        do {
            let new = ProfileLibrary(home: live.settings)
            try repository.save(new)
            library = new
        } catch { errorMessage = error.localizedDescription }
    }

    func save(_ profile: SecurityProfile) -> Bool {
        guard var value = library else { return false }
        do {
            try value.save(profile)
            try repository.save(value)
            library = value
            return true
        } catch { errorMessage = error.localizedDescription; return false }
    }

    func duplicate(_ id: UUID) -> SecurityProfile? {
        guard var value = library else { return nil }
        do {
            let copy = try value.duplicate(id)
            try repository.save(value)
            library = value
            return copy
        } catch { errorMessage = error.localizedDescription; return nil }
    }

    func delete(_ id: UUID) {
        guard var value = library else { return }
        do {
            try value.delete(id)
            try repository.save(value)
            library = value
        } catch { errorMessage = error.localizedDescription }
    }

    func recoverHome() -> SecurityProfile? {
        guard var value = library else { return nil }
        let recovered = value.recoverHome()
        do {
            try repository.save(value)
            library = value
            return recovered
        } catch { errorMessage = error.localizedDescription; return nil }
    }

    func remember(_ network: WiFiNetwork, profileID: UUID?) {
        guard var value = library else { return }
        guard value.association(for: network)?.profileID != profileID else { return }
        do {
            try value.associate(network, with: profileID)
            try repository.save(value)
            library = value
            if profileID != nil && network == wiFi.current { reminder.clear() }
            errorMessage = nil
        } catch { errorMessage = error.localizedDescription }
    }

    func forgetObservation(_ network: WiFiNetwork) {
        updateCatalogue { $0.forget(network) }
    }

    func removeObservationLocation(_ network: WiFiNetwork) {
        updateCatalogue { $0.setLocation(nil, for: [network]) }
    }

    private func updateCatalogue(_ update: (inout NetworkCatalogue) -> Void) {
        guard var value = catalogue else { return }
        update(&value)
        do {
            try catalogueRepository.save(value)
            catalogue = value
            catalogueError = nil
        } catch { catalogueError = error.localizedDescription }
    }

    func exportProfiles(to url: URL) throws {
        guard let library else { throw ModeError.noHomeSnapshot }
        try repository.exportProfiles(library, to: url)
    }

    func importProfiles(from url: URL) throws -> Int {
        let result = try repository.importProfiles(from: url)
        library = result.library
        errorMessage = nil
        return result.added
    }

    func apply(_ profile: SecurityProfile, recovering: Bool = false, on expectedNetwork: WiFiNetwork? = nil) async {
        guard !isBusy else { return }
        wiFi.refresh()
        let networkBeforeApply = wiFi.current
        guard expectedNetwork == nil || networkBeforeApply == expectedNetwork else { return }
        refreshGeneration += 1
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        let recovery: SecuritySettings
        let before: LiveSettings
        do {
            before = try await Self.readLive()
            live = before
            recovery = recovering ? profile.settings : try await applier.recoverableSettings(from: before)
        } catch {
            lastSwitch = SwitchReport(profile: profile, live: live, issue: error.localizedDescription,
                                      recovery: recovering ? profile.settings : nil)
            return
        }
        wiFi.refresh()
        guard expectedNetwork == nil || wiFi.current == expectedNetwork else { return }

        var issue: String?
        do {
            _ = try profile.validated()
            try await applier.apply(profile.settings)
        } catch { issue = error.localizedDescription }

        // Give the existing power rule time to settle after a completed apply.
        if issue == nil {
            for _ in 0..<10 {
                live = try? await Self.readLive()
                if let live, profile.settings.matches(live.settings, onPower: live.onPower) {
                    lastSwitch = SwitchReport(profile: profile, live: live, issue: nil, recovery: nil)
                    if !recovering {
                        lastAppliedID = profile.id
                        UserDefaults.standard.set(profile.id.uuidString, forKey: "activeProfileID")
                        wiFi.refresh()
                        if let networkBeforeApply, networkBeforeApply.bssid != nil, wiFi.current == networkBeforeApply {
                            remember(networkBeforeApply, profileID: profile.id)
                            wiFi.recordCurrent()
                        }
                    }
                    return
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        } else {
            live = try? await Self.readLive()
        }
        let hasChanges = live.map { !recovery.matches($0.settings, onPower: $0.onPower) } ?? true
        let restore = recovering ? profile.settings : (hasChanges ? recovery : nil)
        lastSwitch = SwitchReport(profile: profile, live: live, issue: issue, recovery: restore,
                                  previous: before)
    }
}
