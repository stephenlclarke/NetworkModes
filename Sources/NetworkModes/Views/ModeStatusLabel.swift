import SwiftUI

struct ModeStatusLabel: View {
    @Bindable var store: ProfileStore
    @AppStorage("hasShownSettings") private var hasShownSettings = false

    var body: some View {
        ProfileIconView(icon: store.displayIcon, size: 21, symbolSize: 21)
            .accessibilityLabel("Network Modes")
            .help("Network Modes: \(store.statusTitle)")
            .task {
                await store.refresh()
                if !hasShownSettings {
                    hasShownSettings = true
                    SettingsWindow.show(store: store)
                }
            }
    }
}
