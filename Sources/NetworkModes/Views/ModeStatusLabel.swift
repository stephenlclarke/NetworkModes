import AppKit
import SwiftUI

struct ModeStatusLabel: View {
    @Bindable var store: ProfileStore
    @Environment(\.openSettings) private var openSettings
    @AppStorage("hasShownSettings") private var hasShownSettings = false

    var body: some View {
        ProfileIconView(icon: store.displayIcon, size: 21, symbolSize: 21)
            .accessibilityLabel("Network Modes")
            .help("Network Modes: \(store.statusTitle)")
            .task {
                NetworkModesDelegate.showSettings = {
                    NSApplication.shared.activate(ignoringOtherApps: true)
                    openSettings()
                }
                await store.refresh()
                if !hasShownSettings {
                    hasShownSettings = true
                    NetworkModesDelegate.showSettings?()
                }
            }
    }
}
