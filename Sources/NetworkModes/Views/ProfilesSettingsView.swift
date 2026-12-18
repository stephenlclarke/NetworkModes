import SwiftUI
import NetworkModesCore

struct ProfilesSettingsView: View {
    @Bindable var store: ProfileStore
    @State private var selected: UUID?
    @State private var deleteTarget: UUID?
    @State private var showSwitcher = false

    var body: some View {
        VStack(spacing: 0) {
            profileBrowser
            Divider()
            homeFooter
        }
        .onAppear { selected = selected ?? store.profiles.first?.id }
        .confirmationDialog("Delete this profile?", isPresented: Binding(
            get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }
        )) {
            if let id = deleteTarget {
                Button("Delete Profile", role: .destructive) {
                    store.delete(id)
                    selected = store.profiles.first?.id
                    deleteTarget = nil
                }
            }
        } message: { Text("This removes the saved profile. It does not change your current Mac settings.") }
    }

    private var profileBrowser: some View {
        NavigationSplitView {
            List(store.profiles, selection: $selected) { profile in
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
                    Button { deleteTarget = selected } label: { Image(systemName: "minus") }
                        .help("Delete profile").disabled(selected == nil)
                }
            }
        } detail: {
            if let profile = store.profiles.first(where: { $0.id == selected }) {
                ProfileEditorView(profile: profile, store: store).id(profile.id)
            } else {
                ContentUnavailableView("Choose a profile", systemImage: "shield",
                                       description: Text("Create profiles for home, public Wi-Fi, work, or travel."))
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showSwitcher.toggle() } label: {
                    Label("Switch Profile", systemImage: "shield")
                }
                .popover(isPresented: $showSwitcher) {
                    ModeMenuView(store: store) { show in
                        showSwitcher = false
                        show()
                    }
                }
            }
        }
    }

    private var homeFooter: some View {
        HStack(spacing: 12) {
            Text("Original Home settings are preserved.")
                .font(.caption).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Recover Original Home") { selected = store.recoverHome()?.id }
                .disabled(store.library == nil).fixedSize()
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }

    private func addProfile() {
        guard let settings = store.live?.settings ?? store.library?.originalHome else { return }
        let profile = SecurityProfile(name: "New Profile", settings: settings)
        if store.save(profile) { selected = profile.id }
    }
}
