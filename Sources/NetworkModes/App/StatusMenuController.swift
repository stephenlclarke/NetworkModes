import AppKit
import Network
import Observation
import SwiftUI
import NetworkModesCore

@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private struct Suggestion {
        let network: WiFiNetwork
        let profileID: UUID
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let statusMenu = NSMenu(title: "Network Modes")
    private let profileMenu = NSMenu(title: "Profiles")
    private let store: ProfileStore
    private let networkMonitor = NWPathMonitor()

    init(store: ProfileStore) {
        self.store = store
        super.init()
        item.menu = statusMenu
        statusMenu.autoenablesItems = false
        profileMenu.autoenablesItems = false
        statusMenu.delegate = self
        profileMenu.delegate = self
        configureAppMenu()
        observeStatusItem()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refreshAfterWake),
                                                           name: NSWorkspace.didWakeNotification, object: nil)
        networkMonitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor in await self?.refreshEnvironment() }
        }
        networkMonitor.start(queue: DispatchQueue(label: "tools.xyzzy.NetworkModes.network"))
        store.reminder.onApply = { [weak self] bssid, profileID in
            guard let self, let (network, profile) = store.reminderProfile(bssid: bssid, profileID: profileID)
            else { return }
            apply(profile, on: network)
        }
        store.onAutomaticSwitchResult = { [weak self] result in self?.show(result) }
        Task { await store.refresh() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if menu === statusMenu {
            store.wiFi.refresh()
            let status = NSMenuItem(title: store.menuStatusTitle, action: nil, keyEquivalent: "")
            status.submenu = statusDetails()
            menu.addItem(status)
            menu.addItem(.separator())
            if let network = store.wiFi.current, let profile = store.suggestion {
                let name = profile.name.count > 21 ? String(profile.name.prefix(18)) + "..." : profile.name
                let entry = command("Suggest: \(name)", action: #selector(selectSuggestion(_:)))
                entry.image = NSImage(systemSymbolName: "wifi", accessibilityDescription: nil)
                entry.representedObject = Suggestion(network: network, profileID: profile.id)
                entry.toolTip = "Profile suggestion for \(network.name)"
                entry.isEnabled = !store.isBusy
                menu.addItem(entry)
                menu.addItem(.separator())
            }
        }
        if store.library == nil {
            let save = command("Save Home Snapshot", action: #selector(saveHome))
            save.isEnabled = store.live != nil && store.errorMessage == nil
            menu.addItem(save)
        }
        for profile in store.profiles {
            let entry = command(profile.menuName, action: #selector(selectProfile(_:)))
            entry.representedObject = profile.id
            entry.state = store.activeProfile?.id == profile.id ? .on : .off
            entry.isEnabled = !store.isBusy
            entry.image = profileImage(profile.icon)
            menu.addItem(entry)
        }

        guard menu === statusMenu else {
            if store.lastSwitch != nil {
                menu.addItem(.separator())
                menu.addItem(command("Last Switch Result…", action: #selector(showSwitchResult)))
            }
            return
        }
        menu.addItem(.separator())
        if store.lastSwitch != nil {
            menu.addItem(command("Last Switch Result…", action: #selector(showSwitchResult)))
        }
        menu.addItem(.separator())
        menu.addItem(command("Settings…", action: #selector(showSettings), key: ","))
        menu.addItem(command("About Network Modes", action: #selector(showAbout)))
        menu.addItem(.separator())
        menu.addItem(command("Quit Network Modes", action: #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))
    }

    private func statusDetails() -> NSMenu {
        let menu = NSMenu(title: "Status")
        if let live = store.live {
            menu.addItem(information("Firewall: \(live.settings.firewallEnabled ? "On" : "Off")"))
            menu.addItem(information("Incoming connections: \(live.settings.blockIncoming ? "Blocked" : "App rules")"))
            menu.addItem(information("Stealth mode: \(live.settings.stealthMode ? "On" : "Off")"))
            menu.addItem(information("FileVault: \(live.fileVaultOn ? "On" : "Off")"))
        }
        if let network = store.wiFi.current { menu.addItem(information("Wi-Fi: \(network.name)")) }
        if let result = store.lastSwitch { menu.addItem(information(result.summary)) }
        if store.errorMessage != nil {
            menu.addItem(command("Show Error…", action: #selector(showError)))
        }
        menu.addItem(command("Refresh", action: #selector(refresh)))
        return menu
    }

    private func configureAppMenu() {
        let main = NSMenu()
        let app = NSMenu(title: "Network Modes")
        app.addItem(command("About Network Modes", action: #selector(showAbout)))
        app.addItem(.separator())
        app.addItem(command("Settings…", action: #selector(showSettings), key: ","))
        app.addItem(.separator())
        app.addItem(command("Quit Network Modes", action: #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))

        let edit = NSMenu(title: "Edit")
        for (title, action, key) in [
            ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"),
            ("Select All", "selectAll:", "a"),
        ] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }

        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        for submenu in [app, profileMenu, edit, window] {
            let entry = NSMenuItem()
            entry.submenu = submenu
            main.addItem(entry)
        }
        NSApp.mainMenu = main
        NSApp.windowsMenu = window
    }

    private func command(_ title: String, action: Selector, key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
        entry.target = target ?? self
        return entry
    }

    private func information(_ title: String) -> NSMenuItem {
        NSMenuItem(title: title, action: nil, keyEquivalent: "")
    }

    private func profileImage(_ icon: ProfileIcon) -> NSImage? {
        let renderer = ImageRenderer(content: ProfileIconView(icon: icon, size: 19, symbolSize: 16))
        renderer.scale = item.button?.window?.backingScaleFactor ?? 2
        return renderer.nsImage
    }

    private func observeStatusItem() {
        withObservationTracking {
            guard let button = item.button else { return }
            let title = "Network Modes: \(store.statusTitle)"
            button.image = profileImage(store.displayIcon)
            button.toolTip = title
            button.setAccessibilityLabel(title)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStatusItem() }
        }
    }

    @objc private func selectProfile(_ entry: NSMenuItem) {
        guard !store.isBusy, let id = entry.representedObject as? UUID,
              let profile = store.profiles.first(where: { $0.id == id }) else { return }
        apply(profile)
    }

    @objc private func selectSuggestion(_ entry: NSMenuItem) {
        guard !store.isBusy, let suggestion = entry.representedObject as? Suggestion,
              let profile = store.suggestion, profile.id == suggestion.profileID else { return }
        apply(profile, on: suggestion.network)
    }

    private func apply(_ profile: SecurityProfile, on network: WiFiNetwork? = nil) {
        Task {
            if let network {
                store.wiFi.refresh()
                guard store.wiFi.current == network, store.suggestion?.id == profile.id else { return }
            }
            if !profile.settings.isPublicSafe && !confirm(profile) { return }
            if let network {
                store.wiFi.refresh()
                guard store.wiFi.current == network, store.suggestion?.id == profile.id else { return }
            }
            let priorResult = store.lastSwitch?.id
            await store.apply(profile, on: network)
            if let result = store.lastSwitch, result.id != priorResult, result.issue != nil || !result.verified {
                show(result)
            }
        }
    }

    private func confirm(_ profile: SecurityProfile) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Apply \(profile.menuName)?"
        alert.informativeText = "This profile may allow incoming connections or keep the Mac unlocked. Apply it only on a network you trust."
        let apply = alert.addButton(withTitle: "Apply \(profile.menuName)")
        apply.keyEquivalent = ""
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    @objc private func saveHome() { store.captureHome() }
    private func refreshEnvironment() async {
        store.wiFi.refresh()
        await store.refresh()
    }

    private func show(_ result: SwitchReport) {
        SwitchResultWindow.show(result, store: store) { [weak self] in
            guard let self, !store.isBusy, store.lastSwitch?.id == result.id, let previous = result.recovery else { return }
            let profile = SecurityProfile(name: "Previous Settings", settings: previous)
            guard confirm(profile) else { return }
            Task {
                await store.apply(profile, recovering: true)
                if let recovered = store.lastSwitch { show(recovered) }
            }
        }
    }

    @objc private func refresh() { Task { await refreshEnvironment() } }
    @objc private func refreshAfterWake(_: Notification) { refresh() }
    @objc private func showSettings() { Task { SettingsWindow.show(store: store) } }
    @objc private func showAbout() { Task { AboutPanel.show() } }

    @objc private func showSwitchResult() {
        if let result = store.lastSwitch { Task { show(result) } }
    }

    @objc private func showError() {
        guard let message = store.errorMessage else { return }
        Task {
            let alert = NSAlert()
            alert.messageText = "Network Modes couldn’t complete the last action"
            alert.informativeText = message
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
