import AppKit
import SwiftUI
import NetworkModesCore

@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let statusMenu = NSMenu(title: "Network Modes")
    private let profileMenu = NSMenu(title: "Profiles")
    private let store: ProfileStore

    init(store: ProfileStore) {
        self.store = store
        super.init()
        item.button?.image = NSImage(systemSymbolName: "shield", accessibilityDescription: "Network Modes")
        item.button?.setAccessibilityLabel("Network Modes")
        item.menu = statusMenu
        statusMenu.autoenablesItems = false
        profileMenu.autoenablesItems = false
        statusMenu.delegate = self
        profileMenu.delegate = self
        configureAppMenu()
        Task { await refreshStatus() }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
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

        guard menu === statusMenu else { return }
        menu.addItem(.separator())
        let status = NSMenuItem(title: "Status: \(store.statusTitle)", action: nil, keyEquivalent: "")
        status.submenu = statusDetails()
        menu.addItem(status)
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
        if let result = store.lastResult { menu.addItem(information(result)) }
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

    private func refreshStatus() async {
        await store.refresh()
        item.button?.toolTip = "Network Modes: \(store.statusTitle)"
    }

    @objc private func selectProfile(_ entry: NSMenuItem) {
        guard !store.isBusy, let id = entry.representedObject as? UUID,
              let profile = store.profiles.first(where: { $0.id == id }) else { return }
        Task {
            if !profile.settings.isPublicSafe && !confirm(profile) { return }
            await store.apply(profile)
            item.button?.toolTip = "Network Modes: \(store.statusTitle)"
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
    @objc private func refresh() { Task { await refreshStatus() } }
    @objc private func showSettings() { Task { SettingsWindow.show(store: store) } }
    @objc private func showAbout() { Task { AboutPanel.show() } }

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
