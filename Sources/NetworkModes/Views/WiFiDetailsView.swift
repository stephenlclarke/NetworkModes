import SwiftUI
import NetworkModesCore

struct WiFiDetailsView: View {
    let store: ProfileStore
    let network: WiFiNetwork

    private var record: WiFiRecord? { store.catalogue?.records.first { $0.id == network } }
    private var accessPoint: WiFiNetwork { record?.id ?? network }

    var body: some View {
        Form {
            Section(accessPoint.displayName) {
                LabeledContent("SSID", value: accessPoint.name.isEmpty ? "Hidden" : accessPoint.name)
                LabeledContent("BSSID", value: accessPoint.bssid ?? "Saved by name")
                if accessPoint == store.wiFi.current {
                    LabeledContent("Connection", value: "Connected")
                }
                profileAssociation
            }
            if let association = store.library?.association(for: accessPoint), association.observed != true,
               association.switchLocation != nil || accessPoint == store.wiFi.current {
                Section("Automatic switching location") {
                    if let location = association.switchLocation {
                        observationMap(location, label: "Saved switch location")
                        Button("Remove Saved Switch Location") { store.clearSwitchLocation(for: association.network) }
                    }
                    if accessPoint == store.wiFi.current {
                        Button("Save Current Location for Automatic Switching") {
                            store.saveCurrentSwitchLocation(for: accessPoint)
                        }
                        if let message = store.switchLocationMessage { Text(message).foregroundStyle(.secondary) }
                    }
                }
            }
            if let record {
                if hasRadioDetails(record.reading) { radioDetails(record.reading) }
                Section("Detection") {
                    LabeledContent("First seen", value: record.firstSeen.formatted())
                    LabeledContent("Last seen", value: record.lastSeen.formatted())
                    if let date = record.lastConnected {
                        LabeledContent("Last connected", value: date.formatted())
                    }
                    Button("Remove Saved Observation", role: .destructive) {
                        store.forgetObservation(accessPoint)
                    }
                }
                Section("Observation location") {
                    if let fix = record.location {
                        observationMap(fix)
                        LabeledContent("Coordinates", value: "\(fix.latitude.formatted(.number.precision(.fractionLength(5)))), \(fix.longitude.formatted(.number.precision(.fractionLength(5))))")
                        LabeledContent("Estimated accuracy", value: "\(fix.accuracyMetres.formatted(.number.precision(.fractionLength(0)))) m")
                        LabeledContent("Recorded", value: fix.capturedAt.formatted())
                        Button("Remove Saved Location", role: .destructive) {
                            store.removeObservationLocation(accessPoint)
                        }
                    } else {
                        Text("No observation location recorded.").foregroundStyle(.secondary)
                    }
                    if accessPoint == store.wiFi.current, store.wiFi.recordsLocations {
                        Button("Record Current Location") { store.wiFi.recordCurrent() }
                    }
                }
                if let elements = record.reading.informationElements, !elements.isEmpty {
                    Section {
                        DisclosureGroup("Beacon information elements (\(elements.count) bytes)") {
                            Text(elements.map { String(format: "%02X", $0) }.joined(separator: " "))
                                .font(.caption.monospaced())
                                .textSelection(.enabled)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var profileAssociation: some View {
        if accessPoint.bssid == nil {
            if let profile = store.library?.associatedProfile(for: accessPoint) {
                LabeledContent("Previous profile", value: profile.name)
                Text("Select a detected access point to assign this profile to it.")
                    .foregroundStyle(.secondary)
                Button("Forget Name-Only Association") { store.remember(accessPoint, profileID: nil) }
            }
        } else if store.library != nil {
            if store.library?.association(for: accessPoint)?.observed == true,
               let profile = store.library?.associatedProfile(for: accessPoint) {
                LabeledContent("Observed profile", value: profile.name)
            }
            Picker("Suggested profile", selection: Binding(
                get: {
                    let association = store.library?.association(for: accessPoint)
                    return association?.observed == true ? nil : association?.profileID
                },
                set: { store.remember(accessPoint, profileID: $0) }
            )) {
                Text("Use default").tag(UUID?.none)
                ForEach(store.profiles) { profile in
                    Text(profile.name).tag(Optional(profile.id))
                }
            }
        } else {
            Text("Save your Home snapshot or import profiles to assign a profile.")
                .foregroundStyle(.secondary)
        }
    }

    private func radioDetails(_ reading: WiFiReading) -> some View {
        Section("Radio") {
            if let modes = reading.securityModes, !modes.isEmpty {
                LabeledContent("Advertised security", value: modes.joined(separator: ", "))
            }
            if let security = reading.activeSecurity { LabeledContent("Last connected security", value: security) }
            if let standards = reading.wiFiStandards, !standards.isEmpty {
                LabeledContent("Supported standards", value: standards.joined(separator: ", "))
            }
            if let value = reading.signal { LabeledContent("Signal", value: "\(value) dBm") }
            if let value = reading.noise { LabeledContent("Noise", value: "\(value) dBm") }
            if let signal = reading.signal, let noise = reading.noise {
                LabeledContent("Signal to noise", value: "\(signal - noise) dB")
            }
            if let channel = reading.channel { LabeledContent("Channel", value: String(channel)) }
            if let band = reading.band { LabeledContent("Band", value: band) }
            if let width = reading.channelWidth { LabeledContent("Channel width", value: "\(width) MHz") }
            if let country = reading.countryCode { LabeledContent("Country code", value: country) }
            if let beacon = reading.beaconInterval { LabeledContent("Beacon interval", value: "\(beacon) TU") }
            if let adHoc = reading.isAdHoc { LabeledContent("Mode", value: adHoc ? "Ad hoc" : "Infrastructure") }
            if let standard = reading.activeStandard { LabeledContent("Last connected standard", value: standard) }
            if let rate = reading.transmitRate {
                LabeledContent("Last transmit rate", value: "\(rate.formatted()) Mbit/s")
            }
            if let interface = reading.interfaceName { LabeledContent("Last connected interface", value: interface) }
        }
    }

    private func hasRadioDetails(_ reading: WiFiReading) -> Bool {
        reading.signal != nil || reading.noise != nil || reading.channel != nil || reading.band != nil ||
        reading.channelWidth != nil || reading.countryCode != nil || reading.beaconInterval != nil ||
        reading.isAdHoc != nil || reading.transmitRate != nil || reading.activeStandard != nil ||
        reading.activeSecurity != nil || reading.interfaceName != nil ||
        reading.securityModes?.isEmpty == false || reading.wiFiStandards?.isEmpty == false
    }

    private func observationMap(_ fix: NetworkLocation, label: String = "Observed here") -> some View {
        WiFiLocationMap(fix: fix, label: label, interactionModes: [])
            .frame(width: 360, height: 200)
            .clipped()
            .allowsHitTesting(false)
            .overlay {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { openMap(fix, label: label) }
            }
            .help("Double-click to open the interactive map")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) map preview")
            .accessibilityAction(named: Text("Open Interactive Map")) { openMap(fix, label: label) }
    }

    private func openMap(_ fix: NetworkLocation, label: String) {
        WiFiMapWindow.show(network: accessPoint, fix: fix, label: label,
                           profile: store.library?.associatedProfile(for: accessPoint)?.name,
                           security: record?.reading.activeSecurity ?? record?.reading.securityModes?.joined(separator: ", "))
    }
}
