import AppKit
import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    private let loginItem = SMAppService.mainApp
    @State private var status: SMAppService.Status = .notRegistered
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at Login", isOn: Binding(get: { status == .enabled }, set: setLaunchAtLogin))
                    .disabled(status == .notFound || status == .requiresApproval)
                if status == .requiresApproval {
                    Text("Allow Network Modes in Login Items to launch it when you sign in.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    Button("Remove Login Item", role: .destructive) { setLaunchAtLogin(false) }
                }
                if status == .notFound {
                    Text("Install Network Modes in Applications to use Launch at Login.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let errorMessage {
                    Text(errorMessage).font(.caption).foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { status = loginItem.status }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = loginItem.status
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        errorMessage = nil
        defer { status = loginItem.status }
        do {
            if enabled {
                try loginItem.register()
            } else {
                try loginItem.unregister()
            }
        } catch {
            if !enabled || loginItem.status != .requiresApproval {
                errorMessage = error.localizedDescription
            }
        }
    }
}
