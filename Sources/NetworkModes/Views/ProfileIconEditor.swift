import AppKit
import SwiftUI
import NetworkModesCore

struct ProfileIconEditor: View {
    @Binding var icon: ProfileIcon
    @FocusState private var characterFocused: Bool
    private let fonts = ["System"] + NSFontManager.shared.availableFontFamilies.sorted()

    var body: some View {
        Section("Icon") {
            HStack {
                Text("Preview")
                Spacer()
                ProfileIconView(icon: icon, size: 24).frame(width: 42, height: 32)
            }
            Picker("Icon type", selection: $icon.style) {
                Text("System symbol").tag(ProfileIcon.Style.symbol)
                Text("Emoji or font glyph").tag(ProfileIcon.Style.character)
            }
            if icon.style == .symbol {
                Picker("Symbol", selection: $icon.symbol) {
                    ForEach(ProfileIcon.symbols, id: \.self) { name in
                        Label(name.replacingOccurrences(of: ".", with: " ").capitalized, systemImage: name).tag(name)
                    }
                }
            } else {
                TextField("Emoji or glyph", text: $icon.character).focused($characterFocused)
                HStack {
                    Text("Choose a character")
                    Spacer()
                    Button("Emoji & Symbols...") {
                        characterFocused = true
                        DispatchQueue.main.async { NSApplication.shared.orderFrontCharacterPalette(nil) }
                    }
                }
                Picker("Font", selection: $icon.font) {
                    ForEach(fonts, id: \.self) { name in Text(name).tag(name) }
                }
                Text("Use any installed font, including icon fonts. Emoji keep their native colours; the colour below applies to monochrome glyphs and system symbols.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ColorPicker("Icon colour", selection: Binding(
                get: { icon.colour.swiftUIColor },
                set: { value in
                    if let rgb = NSColor(value).usingColorSpace(.sRGB) {
                        icon.colour = IconColour(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent)
                    }
                }
            ), supportsOpacity: false)
        }
    }
}
