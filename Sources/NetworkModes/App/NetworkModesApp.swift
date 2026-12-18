import AppKit
import SwiftUI

@main
struct NetworkModesApp: App {
    @NSApplicationDelegateAdaptor(NetworkModesDelegate.self) private var delegate
    @State private var store = ProfileStore()

    var body: some Scene {
        MenuBarExtra {
            ModeMenuView(store: store)
        } label: {
            ModeStatusLabel(store: store)
        }
        .menuBarExtraStyle(.window)

        Settings {
            ProfilesSettingsView(store: store)
                .frame(minWidth: 780, minHeight: 600)
        }
    }
}

@MainActor
final class NetworkModesDelegate: NSObject, NSApplicationDelegate {
    static var showSettings: (() -> Void)?

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        Self.showSettings?()
        return true
    }
}
