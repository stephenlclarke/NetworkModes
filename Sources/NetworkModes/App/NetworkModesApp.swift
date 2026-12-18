import AppKit
import SwiftUI

@main
struct NetworkModesApp: App {
    @NSApplicationDelegateAdaptor(NetworkModesDelegate.self) private var delegate
    var body: some Scene {
        MenuBarExtra {
            ModeMenuView(store: delegate.store)
                .background(MenuWindowObserver())
        } label: {
            ModeStatusLabel(store: delegate.store)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class NetworkModesDelegate: NSObject, NSApplicationDelegate {
    let store = ProfileStore()

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        SettingsWindow.show(store: store)
        return true
    }
}
