import AppKit
import SwiftUI
import NetworkModesCore

struct SwitchResultView: View {
    let report: SwitchReport
    let openStayAwakeSettings: () -> Void
    let restorePreviousSettings: () -> Void

    private var previousValues: [ManagedSetting: String]? {
        guard report.recovery != nil, let previous = report.previous else { return nil }
        let rows = report.profile.settings.results(comparedWith: previous)
        return Dictionary(uniqueKeysWithValues: rows.compactMap { row in row.actual.map { (row.setting, $0) } })
    }

    var body: some View {
        let before = previousValues
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(report.profile.name).font(.title2.bold())
                Text(report.summary).font(.headline)
                if let issue = report.issue {
                    Text(issue).foregroundStyle(.secondary)
                }
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                    GridRow {
                        Text("Setting")
                        if before != nil { Text("Before switch") }
                        Text("Profile")
                        Text("Read from Mac")
                        Text("Result")
                    }
                    .font(.subheadline.bold())
                    Divider()
                    ForEach(report.profile.settings.results(comparedWith: report.live)) { row in
                        GridRow {
                            settingsLink(for: row)
                            if let before { Text(before[row.setting] ?? "Unavailable") }
                            Text(row.expected)
                            Text(row.actual ?? "Unavailable")
                            Text(row.status)
                                .foregroundStyle(row.status == "Differs" ? Color.orange : Color.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("Lock screen values are saved preferences. macOS or device management can enforce a separate policy.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if report.recovery != nil {
                    Button("Restore Previous Settings…", action: restorePreviousSettings)
                }
            }
            .padding(22)
        }
        .frame(minWidth: 560, minHeight: 365)
    }

    @ViewBuilder
    private func settingsLink(for row: SettingResult) -> some View {
        if let destination = settingsDestination(for: row.setting) {
            Link(destination: destination.url) { linkLabel(row.name) }
                .help(destination.help)
        } else {
            Button(action: openStayAwakeSettings) { linkLabel(row.name) }
                .buttonStyle(.link)
                .help("Open the stay-awake rule in the Network Modes profile")
        }
    }

    private func linkLabel(_ name: String) -> some View {
        HStack(spacing: 5) {
            Text(name)
            Image(systemName: "arrow.up.right")
                .imageScale(.small)
                .accessibilityHidden(true)
        }
    }

    private func settingsDestination(for setting: ManagedSetting) -> (help: String, url: URL)? {
        switch setting {
        case .firewall, .incomingConnections, .stealthMode:
            return ("Open Network in System Settings, then choose Firewall",
                    URL(string: "x-apple.systempreferences:com.apple.Network-Settings.extension?Firewall")!)
        case .screenSaver:
            if #available(macOS 26, *) {
                return ("Open Screen Saver in System Settings",
                        URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension?ScreenSaver")!)
            }
            fallthrough
        case .batteryDisplay, .powerDisplay, .requirePassword, .passwordDelay:
            return ("Open Lock Screen in System Settings",
                    URL(string: "x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension")!)
        case .stayAwakeRule:
            return nil
        }
    }
}

@MainActor
enum SwitchResultWindow {
    private static var window: NSWindow?

    static func show(_ report: SwitchReport, store: ProfileStore, restore: @escaping () -> Void) {
        if window == nil {
            let resultWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 620, height: 420),
                styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false
            )
            resultWindow.title = "Last Switch Result"
            resultWindow.isReleasedWhenClosed = false
            resultWindow.contentMinSize = NSSize(width: 560, height: 365)
            resultWindow.center()
            window = resultWindow
        }
        window?.contentView = NSHostingView(rootView: SwitchResultView(report: report, openStayAwakeSettings: {
            SettingsWindow.show(store: store, stayAwakeFor: report.profile.id)
        }, restorePreviousSettings: restore))
        if report.recovery != nil, let window, window.frame.width < 730 {
            window.setContentSize(NSSize(width: 730, height: 460))
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
