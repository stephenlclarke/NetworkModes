import AppKit
import MapKit
import SwiftUI
import NetworkModesCore

struct WiFiLocationMap: View {
    let fix: NetworkLocation
    let label: String
    var interactionModes: MapInteractionModes = .all

    var body: some View {
        let centre = CLLocationCoordinate2D(latitude: fix.latitude, longitude: fix.longitude)
        let span = max(400, fix.accuracyMetres * 3)
        let region = MKCoordinateRegion(center: centre, latitudinalMeters: span, longitudinalMeters: span)
        Map(initialPosition: .region(region), interactionModes: interactionModes) {
            Marker(label, coordinate: centre)
            if fix.accuracyMetres > 0 {
                MapCircle(center: centre, radius: fix.accuracyMetres)
                    .foregroundStyle(.blue.opacity(0.15))
            }
        }
        .id(fix)
        .accessibilityLabel(label)
    }
}

@MainActor
enum WiFiMapWindow {
    private static var window: NSWindow?

    static func show(network: WiFiNetwork, fix: NetworkLocation, label: String, profile: String?, security: String?) {
        let mapWindow: NSWindow
        if let window {
            mapWindow = window
        } else {
            mapWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 740, height: 540),
                                 styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            mapWindow.isReleasedWhenClosed = false
            mapWindow.contentMinSize = NSSize(width: 480, height: 400)
            mapWindow.center()
            window = mapWindow
        }
        mapWindow.title = "\(network.displayName) — Wi-Fi Map"
        mapWindow.contentView = NSHostingView(rootView: WiFiMapDetails(
            network: network, fix: fix, label: label, profile: profile, security: security
        ))
        NSApp.activate(ignoringOtherApps: true)
        mapWindow.makeKeyAndOrderFront(nil)
    }
}

private struct WiFiMapDetails: View {
    let network: WiFiNetwork
    let fix: NetworkLocation
    let label: String
    let profile: String?
    let security: String?

    var body: some View {
        VStack(spacing: 0) {
            WiFiLocationMap(fix: fix, label: label)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                LabeledContent("Wi-Fi network", value: network.displayName)
                if let bssid = network.bssid { LabeledContent("Access point", value: bssid) }
                if let security, !security.isEmpty { LabeledContent("Security", value: security) }
                if let profile { LabeledContent("Associated profile", value: profile) }
                LabeledContent(label, value: fix.capturedAt.formatted())
            }
            .textSelection(.enabled)
            .padding(16)
        }
    }
}
