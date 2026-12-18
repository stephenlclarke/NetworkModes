import AppKit
import SwiftUI
import NetworkModesCore

struct NativeIconColourWell: NSViewRepresentable {
    @Binding var colour: IconColour
    @Environment(\.isEnabled) private var isEnabled

    func makeCoordinator() -> Coordinator { Coordinator(colour: $colour) }

    func makeNSView(context: Context) -> ActivatingColourWell {
        let well = ActivatingColourWell()
        well.target = context.coordinator
        well.action = #selector(Coordinator.colourChanged(_:))
        well.setAccessibilityLabel("Icon colour")
        return well
    }

    func updateNSView(_ well: ActivatingColourWell, context: Context) {
        context.coordinator.colour = $colour
        if !isEnabled, well.isActive {
            well.deactivate()
        }
        well.isEnabled = isEnabled
        well.color = NSColor(srgbRed: colour.red, green: colour.green, blue: colour.blue, alpha: 1)
    }

    @MainActor final class Coordinator: NSObject {
        var colour: Binding<IconColour>
        init(colour: Binding<IconColour>) { self.colour = colour }

        @objc func colourChanged(_ sender: NSColorWell) {
            guard sender.isEnabled, let rgb = sender.color.usingColorSpace(.sRGB) else { return }
            colour.wrappedValue = IconColour(
                red: min(1, max(0, rgb.redComponent)), green: min(1, max(0, rgb.greenComponent)),
                blue: min(1, max(0, rgb.blueComponent))
            )
        }
    }
}

final class ActivatingColourWell: NSColorWell {
    override func activate(_ exclusive: Bool) {
        guard isEnabled else { return }
        super.activate(exclusive)
        NSColorPanel.shared.showsAlpha = false
        NSApplication.shared.activate(ignoringOtherApps: true)
        NSColorPanel.shared.makeKeyAndOrderFront(nil)
    }
}
