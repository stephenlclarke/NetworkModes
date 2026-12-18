import AppKit
import SwiftUI
import NetworkModesCore

struct ProfileEditorView: View {
    private static let stayAwakeRow = "stay-awake-rule"
    @State var profile: SecurityProfile
    @Bindable var store: ProfileStore
    let navigation: SettingsNavigation
    private var hasUnsavedChanges: Bool {
        store.profiles.first { $0.id == profile.id } != profile
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                profileForm
                    .onChange(of: navigation.stayAwakeRequest, initial: true) { _, request in
                        guard let request, navigation.profile == profile.id else { return }
                        Task { @MainActor in
                            guard navigation.stayAwakeRequest == request else { return }
                            scroll.scrollTo(Self.stayAwakeRow, anchor: .center)
                            navigation.stayAwakeRequest = nil
                        }
                    }
            }
            Divider()
            saveBar
        }
        .navigationTitle(profile.name)
    }

    private var saveBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let error = store.errorMessage {
                Text(error).foregroundStyle(.red).font(.caption)
            }
            HStack {
                Button("Duplicate") { _ = store.duplicate(profile.id) }
                Spacer()
                if hasUnsavedChanges { Text("Unsaved changes").foregroundStyle(.secondary) }
                Button("Save Profile", action: save)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(!hasUnsavedChanges)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func save() {
        if store.save(profile), let saved = store.profiles.first(where: { $0.id == profile.id }) {
            profile = saved
        }
    }

    private var profileForm: some View {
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
                TimeoutPicker("Display on battery", value: $profile.settings.batteryDisplayMinutes, unit: .minutes)
                TimeoutPicker("Display on power", value: $profile.settings.powerDisplayMinutes, unit: .minutes)
                TimeoutPicker("Screen saver", value: $profile.settings.screenSaverSeconds, unit: .seconds)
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
                    .id(Self.stayAwakeRow)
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
        }
        .formStyle(.grouped)
    }

}

private struct TimeoutPicker: View {
    enum Unit: String {
        case minutes, seconds

        var unitsPerMinute: Int { self == .seconds ? 60 : 1 }
        var maximum: Int { self == .seconds ? 86_400 : 180 }
    }

    let title: String
    let unit: Unit
    @Binding var value: Int
    @State private var showCustom: Bool

    init(_ title: String, value: Binding<Int>, unit: Unit) {
        self.title = title
        self.unit = unit
        _value = value
        _showCustom = State(initialValue: ![0, 5, 15].map { $0 * unit.unitsPerMinute }.contains(value.wrappedValue))
    }

    var body: some View {
        Picker(title, selection: selection) {
            Text("5 minutes").tag(5 * unit.unitsPerMinute)
            Text("15 minutes").tag(15 * unit.unitsPerMinute)
            Text("Never").tag(0)
            Text("Custom").tag(-1)
        }
        if showCustom {
            LabeledContent("\(title) (\(unit.rawValue))") {
                TextField("Custom \(title.lowercased()) in \(unit.rawValue)", value: customValue, format: .number.grouping(.never))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 76)
            }
        }
    }

    private var selection: Binding<Int> {
        Binding(
            get: { showCustom ? -1 : value },
            set: { choice in
                showCustom = choice == -1
                if !showCustom { value = choice }
            }
        )
    }

    private var customValue: Binding<Int> {
        Binding(get: { value }, set: { value = min(max(0, $0), unit.maximum) })
    }
}
