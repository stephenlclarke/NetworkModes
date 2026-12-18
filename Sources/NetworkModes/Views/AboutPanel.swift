import AppKit
import SwiftUI

@MainActor
enum AboutPanel {
    private static let window: NSWindow = {
        let panel = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 340),
            styleMask: [.titled, .closable], backing: .buffered, defer: false
        )
        panel.title = "About Network Modes"
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: AboutDetails())
        panel.center()
        return panel
    }()

    static func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    static func close() {
        window.close()
    }
}

private struct AboutDetails: View {
    var body: some View {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unavailable"
        let commit = bundle.object(forInfoDictionaryKey: "NetworkModesCommit") as? String ?? "Unavailable"
        let releaseDate = bundle.object(forInfoDictionaryKey: "NetworkModesReleaseDate") as? String ?? "Unreleased"

        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityLabel("Network Modes icon")
            Text("Network Modes").font(.title2.bold())
            Text("Version \(version)").foregroundStyle(.secondary)
            Text("info@xyzzy.engineering").textSelection(.enabled)
            VStack(spacing: 4) {
                Text("Commit").foregroundStyle(.secondary)
                Text(commit)
                    .font(.system(.callout, design: .monospaced))
                    .fixedSize(horizontal: true, vertical: false)
                    .textSelection(.enabled)
            }
            VStack(spacing: 4) {
                Text("Release date").foregroundStyle(.secondary)
                Text(releaseDate)
            }
            Button("OK") { AboutPanel.close() }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
        }
        .frame(width: 420, height: 340)
    }
}
