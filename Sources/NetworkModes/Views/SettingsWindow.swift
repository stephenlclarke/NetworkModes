import AppKit
import SwiftUI

@MainActor @Observable
final class SettingsNavigation {
    enum Tab { case profiles, wiFi, general }

    var tab: Tab = .profiles
    var profile: UUID?
    var stayAwakeRequest: UUID?
}

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?
    private static let navigation = SettingsNavigation()

    static func show(store: ProfileStore, stayAwakeFor profileID: UUID? = nil) {
        @Bindable var selection = navigation
        if window == nil {
            let settings = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 900, height: 680),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered, defer: false
            )
            settings.title = "Network Modes Settings"
            settings.isReleasedWhenClosed = false
            settings.isMovableByWindowBackground = true
            settings.contentView = NSHostingView(rootView: TabView(selection: $selection.tab) {
                ProfilesSettingsView(store: store, navigation: navigation)
                    .tabItem { Label("Profiles", systemImage: "shield") }
                    .tag(SettingsNavigation.Tab.profiles)
                NetworkSettingsView(store: store)
                    .tabItem { Label("Wi-Fi", systemImage: "wifi") }
                    .tag(SettingsNavigation.Tab.wiFi)
                GeneralSettingsView()
                    .tabItem { Label("General", systemImage: "gear") }
                    .tag(SettingsNavigation.Tab.general)
            })
            settings.contentMinSize = NSSize(width: 780, height: 600)
            settings.standardWindowButton(.zoomButton)?.isEnabled = false
            settings.center()
            window = settings
        }

        if let profileID, store.profiles.contains(where: { $0.id == profileID }) {
            navigation.profile = profileID
            navigation.tab = .profiles
            navigation.stayAwakeRequest = UUID()
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}
