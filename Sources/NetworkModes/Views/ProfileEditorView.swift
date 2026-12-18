import AppKit
import SwiftUI
import NetworkModesCore

struct ProfileEditorView: View {
    @State var profile: SecurityProfile
    @Bindable var store: ProfileStore
    @State private var saved = false

    var body: some View {
        Form {
            Section("Profile") {
                TextField("Name", text: $profile.name)
                Text("Editing a profile does not apply it. Use the menu bar to switch profiles.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ProfileIconEditor(icon: $profile.icon)
            Section("Network protection") {
                Toggle("Enable firewall", isOn: $profile.settings.firewallEnabled)
                    .onChange(of: profile.settings.firewallEnabled) { _, enabled in
                        if !enabled { profile.settings.blockIncoming = false; profile.settings.stealthMode = false }
                    }
                Toggle("Block all incoming connections", isOn: $profile.settings.blockIncoming)
                    .disabled(!profile.settings.firewallEnabled)
                Toggle("Enable stealth mode", isOn: $profile.settings.stealthMode)
                    .disabled(!profile.settings.firewallEnabled)
                Text("Internet access stays available. Blocking incoming connections also blocks other devices connecting into this Mac, including over Thunderbolt.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Display and screen lock") {
                Stepper("Display on battery: \(minutes(profile.settings.batteryDisplayMinutes))",
                        value: $profile.settings.batteryDisplayMinutes, in: 0...180)
                Stepper("Display on power: \(minutes(profile.settings.powerDisplayMinutes))",
                        value: $profile.settings.powerDisplayMinutes, in: 0...180)
                Stepper("Screen saver: \(minutes(profile.settings.screenSaverSeconds / 60))",
                        value: Binding(get: { profile.settings.screenSaverSeconds / 60 },
                                       set: { profile.settings.screenSaverSeconds = $0 * 60 }), in: 0...180)
                Picker("Require password", selection: $profile.settings.requirePassword) {
                    Text("Use macOS default").tag(Int?.none)
                    Text("Yes").tag(Int?.some(1))
                    Text("No").tag(Int?.some(0))
                }
                Picker("Password delay", selection: $profile.settings.passwordDelaySeconds) {
                    Text("Use macOS default").tag(Int?.none)
                    Text("Immediately").tag(Int?.some(0))
                    Text("5 seconds").tag(Int?.some(5))
                    Text("1 minute").tag(Int?.some(60))
                    Text("5 minutes").tag(Int?.some(300))
                }
                Toggle("Use existing stay-awake rule on power", isOn: $profile.settings.powerRuleEnabled)
                Text("The stay-awake option uses your existing local.power-screen rule. iPhone Mirroring or device management can enforce a password independently.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Wi-Fi privacy") {
                Text("Per-network auto-join, private Wi-Fi addresses, and IP tracking protection are managed in macOS Wi-Fi settings.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Open Wi-Fi Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!)
                }
            }
            HStack {
                Button("Duplicate") { _ = store.duplicate(profile.id) }
                Spacer()
                if saved { Text("Saved").foregroundStyle(.secondary) }
                Button("Save Profile") { saved = store.save(profile) }.buttonStyle(.borderedProminent)
            }
            if let error = store.errorMessage { Text(error).foregroundStyle(.red).font(.caption) }
        }
        .formStyle(.grouped)
        .navigationTitle(profile.name)
        .onChange(of: profile) { _, _ in saved = false }
    }

    private func minutes(_ value: Int) -> String { value == 0 ? "Never" : "\(value) min" }
}
