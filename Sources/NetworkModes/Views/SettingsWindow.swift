import AppKit
import SwiftUI

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?

    static func show(store: ProfileStore) {
        if window == nil {
            let settings = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 900, height: 680),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered, defer: false
            )
            settings.title = "Network Modes Settings"
            settings.isReleasedWhenClosed = false
            settings.isMovableByWindowBackground = true
            settings.contentView = NSHostingView(rootView: ProfilesSettingsView(store: store))
            settings.contentMinSize = NSSize(width: 780, height: 600)
            settings.standardWindowButton(.zoomButton)?.isEnabled = false
            settings.center()
            window = settings
        }

        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}
