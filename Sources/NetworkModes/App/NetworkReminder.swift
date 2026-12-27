import Foundation
import Observation
import UserNotifications

@MainActor @Observable
final class NetworkReminder: NSObject, UNUserNotificationCenterDelegate {
    private static let identifier = "unfamiliar-wifi"
    private static let savedNetworkCategory = "saved-wifi-profile"
    private nonisolated static let applyAction = "apply-public-profile"
    private static let preference = "remindOnUnfamiliarWiFi"
    private let centre = UNUserNotificationCenter.current()
    private var lastBSSID: String?
    private var generation = 0
    private(set) var isEnabled = UserDefaults.standard.bool(forKey: preference)
    private(set) var message: String?
    var onApply: ((String, UUID) -> Void)?

    override init() {
        super.init()
        centre.delegate = self
        centre.setNotificationCategories([
            UNNotificationCategory(identifier: Self.identifier,
                                   actions: [UNNotificationAction(identifier: Self.applyAction,
                                                                  title: "Apply Public Settings", options: .foreground)],
                                   intentIdentifiers: []),
            UNNotificationCategory(identifier: Self.savedNetworkCategory,
                                   actions: [UNNotificationAction(identifier: Self.applyAction,
                                                                  title: "Switch Profile…", options: .foreground)],
                                   intentIdentifiers: []),
        ])
    }

    func setEnabled(_ enabled: Bool) async {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.preference)
        message = nil
        if enabled {
            do {
                let granted = try await centre.requestAuthorization(options: [.alert])
                if !granted, isEnabled {
                    message = "Allow Network Modes in macOS Notifications to receive Wi-Fi reminders."
                }
            } catch { message = error.localizedDescription }
        } else {
            clear()
        }
    }

    func offer(bssid: String, profileID: UUID, profileName: String, isUnfamiliar: Bool) async {
        guard isEnabled, bssid != lastBSSID else { return }
        lastBSSID = bssid
        let requestGeneration = generation
        let content = UNMutableNotificationContent()
        content.title = isUnfamiliar ? "Unfamiliar Wi-Fi network" : "Returned to saved Wi-Fi"
        content.body = isUnfamiliar ? "Apply Public settings for this connection?" : "Switch to \(profileName)?"
        content.categoryIdentifier = isUnfamiliar ? Self.identifier : Self.savedNetworkCategory
        content.userInfo = ["bssid": bssid, "profileID": profileID.uuidString]
        do {
            try await centre.add(UNNotificationRequest(identifier: Self.identifier, content: content, trigger: nil))
            if requestGeneration != generation && lastBSSID == nil { clear() }
        } catch { message = "Could not show the Wi-Fi reminder. \(error.localizedDescription)" }
    }

    func clear() {
        generation += 1
        lastBSSID = nil
        centre.removeDeliveredNotifications(withIdentifiers: [Self.identifier])
        centre.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
    }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, willPresent _: UNNotification) async
    -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == Self.applyAction,
              let bssid = response.notification.request.content.userInfo["bssid"] as? String,
              let value = response.notification.request.content.userInfo["profileID"] as? String,
              let profileID = UUID(uuidString: value)
        else { return }
        await MainActor.run { onApply?(bssid, profileID) }
    }
}
