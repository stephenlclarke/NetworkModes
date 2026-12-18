import AppKit
import SwiftUI
import NetworkModesCore

struct ModeMenuView: View {
    @Bindable var store: ProfileStore
    var scrolls = false
    var openWindow: (@escaping @MainActor () -> Void) -> Void
    @State private var pending: SecurityProfile?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if scrolls {
                ScrollView {
                    details
                }
                .defaultScrollAnchor(.top)
            } else {
                details
            }
            Divider()
            actions
        }
        .padding(16).frame(width: 320)
        .task { await store.refresh() }
        .confirmationDialog("Apply \(pending?.name ?? "profile")?", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        )) {
            if let profile = pending {
                Button("Apply \(profile.menuName)") { Task { await store.apply(profile) }; pending = nil }
            }
        } message: {
            Text("This profile may allow incoming connections or keep the Mac unlocked. Apply it only on a network you trust.")
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ProfileIconView(icon: store.displayIcon, size: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Network Modes").font(.headline)
                    Text(store.statusTitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if store.isBusy { ProgressView().controlSize(.small) }
            }
            Divider()
            if store.library == nil {
                Text("Save your current trusted settings before using profiles.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Save Home Snapshot") { store.captureHome() }.disabled(store.live == nil)
            }
            ForEach(store.profiles) { profile in
                Button {
                    if profile.settings.isPublicSafe { Task { await store.apply(profile) } }
                    else { pending = profile }
                } label: {
                    HStack {
                        ProfileIconView(icon: profile.icon)
                        Text(profile.menuName)
                        Spacer()
                        if store.activeProfile?.id == profile.id { Image(systemName: "checkmark") }
                    }.frame(maxWidth: .infinity)
                }
                .disabled(store.isBusy)
            }
            if let live = store.live {
                Divider()
                status("Firewall", live.settings.firewallEnabled ? "On" : "Off")
                status("Incoming connections", live.settings.blockIncoming ? "Blocked" : "App rules")
                status("Stealth mode", live.settings.stealthMode ? "On" : "Off")
                status("FileVault", live.fileVaultOn ? "On" : "Off")
            }
            if let result = store.lastResult { Text(result).font(.caption).foregroundStyle(.secondary) }
            if let error = store.errorMessage { Text(error).font(.caption).foregroundStyle(.red).textSelection(.enabled) }
        }
    }

    private var actions: some View {
        HStack {
            Button("About") { openWindow { AboutPanel.show() } }
            Button {
                openWindow { SettingsWindow.show(store: store) }
            } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            Spacer()
            Button("Refresh") { Task { await store.refresh() } }.disabled(store.isBusy)
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .font(.callout)
    }

    private func status(_ title: String, _ value: String) -> some View {
        HStack { Text(title).foregroundStyle(.secondary); Spacer(); Text(value) }.font(.caption)
    }
}
