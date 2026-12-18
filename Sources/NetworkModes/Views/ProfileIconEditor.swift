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
                ProfileIconView(icon: icon, size: 36).frame(minWidth: 63, minHeight: 48)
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
            HStack {
                Text("Icon colour")
                Spacer()
                NativeIconColourWell(colour: $icon.colour).frame(width: 52, height: 26)
            }
        }
    }
}
