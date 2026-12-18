import Foundation
import Observation
import NetworkModesCore

@Observable @MainActor
final class ProfileStore {
    var library: ProfileLibrary?
    var live: LiveSettings?
    var isBusy = false
    var errorMessage: String?
    var lastResult: String?
    private var lastAppliedID = UserDefaults.standard.string(forKey: "activeProfileID").flatMap(UUID.init(uuidString:))
    private let repository = ProfileRepository()
    private let applier = ProfileApplier()

    init() {
        do {
            if FileManager.default.fileExists(atPath: repository.url.path) {
                library = try repository.load()
            }
        } catch { errorMessage = error.localizedDescription }
    }

    var profiles: [SecurityProfile] { library?.profiles ?? [] }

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

    var displayIcon: ProfileIcon {
        if !isBusy, let activeProfile { return activeProfile.icon }
        return ProfileIcon(symbol: "questionmark.shield", colour: IconColour(red: 0.5, green: 0.5, blue: 0.5))
    }

    func refresh() async {
        do { live = try await Task.detached { try SettingsReader().read() }.value }
        catch { errorMessage = error.localizedDescription; live = nil }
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

    func apply(_ profile: SecurityProfile) async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        lastResult = nil
        defer { isBusy = false }
        do {
            _ = try profile.validated()
            try await applier.apply(profile.settings)
            // Give the existing power rule time to run once before checking its result.
            for _ in 0..<10 {
                await refresh()
                if let live, profile.settings.matches(live.settings, onPower: live.onPower) {
                    lastAppliedID = profile.id
                    UserDefaults.standard.set(profile.id.uuidString, forKey: "activeProfileID")
                    lastResult = "\(profile.name) applied and verified."
                    return
                }
                try await Task.sleep(for: .milliseconds(200))
            }
            throw ModeError.commandFailed("Some settings differ from this profile. Check the live status and macOS Lock Screen settings.")
        } catch {
            let message = error.localizedDescription
            await refresh()
            errorMessage = message
        }
    }
}
