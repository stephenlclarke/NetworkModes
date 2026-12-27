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
    private(set) var automaticallySwitchProfiles = UserDefaults.standard.bool(forKey: "automaticallySwitchProfiles")
    private(set) var switchLocationMessage: String?
    var onAutomaticSwitchResult: ((SwitchReport) -> Void)?
    private var lastAppliedID = UserDefaults.standard.string(forKey: "activeProfileID").flatMap(UUID.init(uuidString:))
    private let repository: ProfileRepository
    private let catalogueRepository: NetworkCatalogueRepository
    private let applier = ProfileApplier()
    @ObservationIgnored private var refreshGeneration = 0
    @ObservationIgnored private var checkedAutomaticSwitch = false
    @ObservationIgnored private var checkingAutomaticSwitch = false
    @ObservationIgnored private var pendingSwitchLocation: WiFiNetwork?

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
        wiFi.onConnectionChange = { [weak self] _ in
            self?.reminder.clear()
            self?.checkedAutomaticSwitch = false
            self?.checkingAutomaticSwitch = false
            self?.pendingSwitchLocation = nil
            self?.switchLocationMessage = nil
            Task { @MainActor in await self?.refresh() }
        }
        wiFi.onCurrentLocation = { [weak self] network, fix in
            Task { @MainActor in await self?.handleSwitchLocation(fix, for: network) }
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

    func setAutomaticSwitching(_ enabled: Bool) {
        automaticallySwitchProfiles = enabled
        UserDefaults.standard.set(enabled, forKey: "automaticallySwitchProfiles")
        // Enabling this setting takes effect on the next connection change.
        checkedAutomaticSwitch = wiFi.current != nil
        checkingAutomaticSwitch = false
    }

    func saveCurrentSwitchLocation(for network: WiFiNetwork) {
        wiFi.refresh()
        guard let current = wiFi.current, current == network,
              library?.preferredProfile(for: current) != nil else { return }
        pendingSwitchLocation = current
        checkingAutomaticSwitch = false
        switchLocationMessage = "Reading current location…"
        wiFi.requestCurrentLocation(for: current)
    }

    func clearSwitchLocation(for network: WiFiNetwork) {
        pendingSwitchLocation = nil
        updateSwitchLocation(nil, for: network)
    }

    private func updateSwitchLocation(_ fix: NetworkLocation?, for network: WiFiNetwork) {
        guard var value = library else { return }
        do {
            if fix != nil, let profile = value.preferredProfile(for: network) {
                try value.associate(network, with: profile.id)
            }
            try value.setSwitchLocation(fix, for: network, at: Date())
            try repository.save(value)
            library = value
            switchLocationMessage = nil
        } catch { switchLocationMessage = error.localizedDescription }
    }

    private func handleSwitchLocation(_ fix: NetworkLocation?, for network: WiFiNetwork) async {
        wiFi.refresh()
        guard wiFi.current?.matchesAccessPoint(network) == true else { return }
        if pendingSwitchLocation?.matchesAccessPoint(network) == true {
            pendingSwitchLocation = nil
            guard let fix, fix.isRecentAndAccurate(at: Date()) else {
                switchLocationMessage = "An accurate location is unavailable. Try saving again."
                return
            }
            updateSwitchLocation(fix, for: network)
            return
        }
        guard checkingAutomaticSwitch else { return }
        checkingAutomaticSwitch = false
        guard automaticallySwitchProfiles, !isBusy, let fix,
              let profile = library?.automaticProfile(for: network, location: fix, at: Date()),
              suggestion?.id == profile.id else {
            await offerReminder(for: network)
            return
        }
        let previousResult = lastSwitch?.id
        await apply(profile, on: network, verifiedLocation: fix)
        if let result = lastSwitch, result.id != previousResult, result.issue != nil || !result.verified {
            onAutomaticSwitchResult?(result)
        }
    }

    private func offerReminder(for network: WiFiNetwork?) async {
        guard !isBusy, let network, wiFi.current?.matchesAccessPoint(network) == true, let bssid = network.bssid,
              let profile = suggestion
        else { return }
        await reminder.offer(bssid: bssid, profileID: profile.id, profileName: profile.menuName,
                             isUnfamiliar: library?.unfamiliarNetworkProfile(for: network) != nil)
    }

    func reminderProfile(bssid: String, profileID: UUID) -> (WiFiNetwork, SecurityProfile)? {
        wiFi.refresh()
        guard !isBusy, reminder.isEnabled, let network = wiFi.current, network.bssid == bssid,
              let profile = suggestion, profile.id == profileID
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
        let network = wiFi.current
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
            return
        }
        wiFi.refresh()
        guard let network, wiFi.current?.matchesAccessPoint(network) == true else { return }
        if let profile = activeProfile { remember(network, profileID: profile.id, observed: true) }
        guard !checkingAutomaticSwitch else { return }
        if automaticallySwitchProfiles && !checkedAutomaticSwitch && pendingSwitchLocation == nil,
           suggestion != nil, library?.association(for: network)?.switchLocation != nil {
            checkedAutomaticSwitch = true
            checkingAutomaticSwitch = true
            wiFi.requestCurrentLocation(for: network)
            return
        }
        await offerReminder(for: network)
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
            Task { await refresh() }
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

    func remember(_ network: WiFiNetwork, profileID: UUID?, observed: Bool = false) {
        guard var value = library else { return }
        let accessPoint = wiFi.current == network ? wiFi.current ?? network : network
        do {
            guard try value.associate(accessPoint, with: profileID, observed: observed) else { return }
            try repository.save(value)
            library = value
            if !observed && profileID != nil && network == wiFi.current { reminder.clear() }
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
        Task { await refresh() }
        return result.added
    }

    func apply(_ profile: SecurityProfile, recovering: Bool = false, on expectedNetwork: WiFiNetwork? = nil,
               verifiedLocation: NetworkLocation? = nil) async {
        guard !isBusy else { return }
        wiFi.refresh()
        let networkBeforeApply = wiFi.current
        if let expectedNetwork, networkBeforeApply?.matchesAccessPoint(expectedNetwork) != true { return }
        refreshGeneration += 1
        isBusy = true
        errorMessage = nil
        defer {
            isBusy = false
            if let networkBeforeApply {
                if wiFi.current?.matchesAccessPoint(networkBeforeApply) != true { Task { await refresh() } }
            } else if wiFi.current != nil {
                Task { await refresh() }
            }
        }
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
        if let expectedNetwork, wiFi.current?.matchesAccessPoint(expectedNetwork) != true { return }
        if let verifiedLocation {
            guard automaticallySwitchProfiles, let current = wiFi.current,
                  library?.automaticProfile(for: current, location: verifiedLocation, at: Date()) == profile else {
                Task { await offerReminder(for: expectedNetwork) }
                return
            }
            guard !profile.settings.matches(before.settings, onPower: before.onPower) else { return }
        }

        var issue: String?
        do {
            _ = try profile.validated()
            try await applier.apply(profile.settings, allowAdministratorPrompt: verifiedLocation == nil)
        } catch ModeError.administratorApprovalRequired {
            if let expectedNetwork { Task { await offerReminder(for: expectedNetwork) } }
            return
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
                        if let networkBeforeApply, wiFi.current?.matchesAccessPoint(networkBeforeApply) == true {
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
