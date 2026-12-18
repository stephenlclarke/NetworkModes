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
            LabeledContent("Icon type") {
                HStack(spacing: 8) {
                    Picker("Icon type", selection: $icon.style) {
                        Text("System symbol").tag(ProfileIcon.Style.symbol)
                        Text("Emoji or font glyph").tag(ProfileIcon.Style.character)
                    }
                    .fixedSize()
                    if icon.style == .symbol {
                        Picker("Symbol", selection: $icon.symbol) {
                            ForEach(ProfileIcon.symbols, id: \.self) { name in
                                Label(name.replacingOccurrences(of: ".", with: " ").capitalized, systemImage: name)
                                    .tag(name)
                            }
                        }
                        .fixedSize()
                    } else {
                        TextField("Emoji or glyph", text: $icon.character)
                            .focused($characterFocused)
                            .font(.system(size: 25))
                            .multilineTextAlignment(.center)
                            .frame(width: 82)
                            .accessibilityLabel("Emoji or glyph")
                            .onChange(of: icon.character) { _, value in
                                if value.count > 1 {
                                    icon.character = String(value.prefix(1))
                                }
                            }
                    }
                    NativeIconColourWell(colour: $icon.colour)
                        .frame(width: 52, height: 26)
                        .disabled(icon.usesNativeEmojiColour)
                        .opacity(icon.usesNativeEmojiColour ? 0.4 : 1)
                        .help(icon.usesNativeEmojiColour ? "Emoji use their native colours." : "Choose an icon colour.")
                }
                .labelsHidden()
                .accessibilityElement(children: .contain)
            }
            if icon.style == .character {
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
                Text("Use any installed font, including icon fonts. Emoji use their native colours.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
