import AppKit
import SwiftUI
import NetworkModesCore

struct NetworkSettingsView: View {
    let store: ProfileStore
    @State private var selected: WiFiNetwork?

    private var entries: [WiFiNetwork] {
        let detected = store.catalogue?.records.map(\.id) ?? []
        let remembered = store.library?.networkAssociations.map(\.network) ?? []
        let observed = Set(detected)
        return detected + remembered.filter { !observed.contains($0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            HSplitView {
                List(entries, id: \.self, selection: $selected) { network in
                    VStack(alignment: .leading, spacing: 3) {
                        Label(network.displayName, systemImage: network == store.wiFi.current ? "wifi" : "wifi.circle")
                            .lineLimit(1)
                        Text(network.bssid ?? "Saved by name")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .tag(network)
                }
                .frame(minWidth: 200, idealWidth: 235, maxWidth: 320)
                if let selected {
                    WiFiDetailsView(store: store, network: selected)
                        .id(selected)
                        .frame(minWidth: 450)
                } else {
                    ContentUnavailableView("No Wi-Fi network selected", systemImage: "wifi",
                                           description: Text("Scan nearby or choose an access point from the list."))
                        .frame(minWidth: 450)
                }
            }
        }
        .onAppear {
            store.wiFi.refresh()
            selectEntry()
        }
        .onChange(of: entries) { _, _ in selectEntry() }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle("Enable Wi-Fi detection and suggestions", isOn: Binding(
                    get: { store.wiFi.isEnabled }, set: { store.wiFi.setEnabled($0) }
                ))
                Spacer()
                if store.wiFi.isScanning { ProgressView().controlSize(.small) }
                Button("Scan Nearby") { Task { await store.wiFi.scan() } }
                    .disabled(!store.wiFi.isEnabled || store.wiFi.needsPermission || store.wiFi.isScanning)
            }
            Toggle("Remind me to switch profiles on Wi-Fi", isOn: Binding(
                get: { store.reminder.isEnabled },
                set: { enabled in Task { await store.setNetworkReminders(enabled) } }
            ))
            .disabled(!store.wiFi.isEnabled || store.wiFi.needsPermission)
            Toggle("Switch automatically at saved Wi-Fi locations", isOn: Binding(
                get: { store.automaticallySwitchProfiles },
                set: { enabled in store.setAutomaticSwitching(enabled) }
            ))
            .disabled(!store.wiFi.isEnabled || store.wiFi.needsPermission)
            HStack {
                Toggle("Record observation locations", isOn: Binding(
                    get: { store.wiFi.recordsLocations }, set: { store.wiFi.setRecordsLocations($0) }
                ))
                .disabled(!store.wiFi.isEnabled || store.wiFi.needsPermission)
                Spacer()
                if let current = store.wiFi.current {
                    Button("Current Wi-Fi") { selected = current }
                        .disabled(current.bssid == nil)
                }
            }
            if store.wiFi.needsPermission {
                HStack {
                    Text("Allow Location Services to read Wi-Fi names and access points.")
                    Button("Open Location Services") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
                    }
                }
                .foregroundStyle(.secondary)
            }
            if let error = store.catalogueError ?? store.errorMessage {
                Text(error).foregroundStyle(.red)
            } else if let message = store.reminder.message ?? store.wiFi.locationMessage ?? store.wiFi.scanMessage {
                Text(message).foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .padding(14)
    }

    private func selectEntry() {
        if let selected, entries.contains(selected) { return }
        selected = entries.first { $0 == store.wiFi.current } ?? entries.first
    }
}

extension WiFiNetwork {
    var displayName: String { name.isEmpty ? "Hidden network" : name }
}
