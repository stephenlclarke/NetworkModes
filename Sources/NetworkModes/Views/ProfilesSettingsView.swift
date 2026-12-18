import AppKit
import SwiftUI
import UniformTypeIdentifiers
import NetworkModesCore

struct ProfilesSettingsView: View {
    @Bindable var store: ProfileStore
    @Bindable var navigation: SettingsNavigation
    @State private var deleteTarget: UUID?
    @State private var fileMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            profileBrowser
            Divider()
            homeFooter
        }
        .onAppear { navigation.profile = navigation.profile ?? store.profiles.first?.id }
        .confirmationDialog("Delete this profile?", isPresented: Binding(
            get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }
        )) {
            if let id = deleteTarget {
                Button("Delete Profile", role: .destructive) {
                    store.delete(id)
                    navigation.profile = store.profiles.first?.id
                    deleteTarget = nil
                }
            }
        } message: { Text("This removes the saved profile. It does not change your current Mac settings.") }
        .alert("Profile Files", isPresented: Binding(
            get: { fileMessage != nil }, set: { if !$0 { fileMessage = nil } }
        )) {} message: { Text(fileMessage ?? "") }
    }

    private var profileBrowser: some View {
        NavigationSplitView {
            List(store.profiles, selection: $navigation.profile) { profile in
                HStack(spacing: 8) {
                    ProfileIconView(icon: profile.icon).frame(minWidth: 26)
                    Text(profile.name)
                }
                    .tag(profile.id)
            }
            .navigationTitle("Profiles")
            .navigationSplitViewColumnWidth(min: 170, ideal: 200)
            .toolbar {
                ToolbarItemGroup {
                    Button { addProfile() } label: { Image(systemName: "plus") }.help("New profile")
                    Button { deleteTarget = navigation.profile } label: { Image(systemName: "minus") }
                        .help("Delete profile").disabled(navigation.profile == nil)
                }
            }
        } detail: {
            if let profile = store.profiles.first(where: { $0.id == navigation.profile }) {
                ProfileEditorView(profile: profile, store: store, navigation: navigation).id(profile.id)
            } else {
                ContentUnavailableView("Choose a profile", systemImage: "shield",
                                       description: Text("Create profiles for home, public Wi-Fi, work, or travel."))
            }
        }
    }

    private var homeFooter: some View {
        HStack(spacing: 12) {
            Button("Import Profiles…", action: importProfiles)
            Button("Export Profiles…", action: exportProfiles)
                .disabled(store.library == nil)
            Spacer()
            Button("Recover Original Home") { navigation.profile = store.recoverHome()?.id }
                .disabled(store.library == nil).fixedSize()
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }

    private func addProfile() {
        guard let settings = store.live?.settings ?? store.library?.originalHome else { return }
        let profile = SecurityProfile(name: "New Profile", settings: settings)
        if store.save(profile) { navigation.profile = profile.id }
    }

    private func importProfiles() {
        let panel = NSOpenPanel()
        panel.title = "Import Profiles"
        panel.prompt = "Import"
        panel.message = "Add profiles from a backup. Any original Home snapshot on this Mac is kept."
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let added = try store.importProfiles(from: url)
            navigation.profile = navigation.profile ?? store.profiles.first?.id
            switch added {
            case 0: fileMessage = "All profiles in this backup are already present."
            case 1: fileMessage = "Imported 1 profile."
            default: fileMessage = "Imported \(added) profiles."
            }
        } catch { fileMessage = "Import failed. \(error.localizedDescription)" }
    }

    private func exportProfiles() {
        let panel = NSSavePanel()
        panel.title = "Export Profiles"
        panel.prompt = "Export"
        panel.nameFieldStringValue = "Network Modes Profiles.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try store.exportProfiles(to: url) }
        catch { fileMessage = "Export failed. \(error.localizedDescription)" }
    }
}
