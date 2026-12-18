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
            LabeledContent("Type") {
                HStack(spacing: 8) {
                    Picker("Icon type", selection: $icon.style) {
                        Text("System symbol").tag(ProfileIcon.Style.symbol)
                        Text("Emoji or glyph").tag(ProfileIcon.Style.character)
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
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.center)
                            .frame(width: 82)
                            .accessibilityLabel("Emoji or glyph")
                            .onChange(of: icon.character) { _, value in
                                if value.count > 1 {
                                    icon.character = String(value.prefix(1))
                                }
                            }
                        Button {
                            characterFocused = true
                            DispatchQueue.main.async { NSApplication.shared.orderFrontCharacterPalette(nil) }
                        } label: {
                            Image(systemName: "face.smiling")
                        }
                        .accessibilityLabel("Emoji & Symbols")
                        .help("Choose an emoji or symbol")
                        .fixedSize()
                    }
                    if !icon.usesNativeEmojiColour {
                        NativeIconColourWell(colour: $icon.colour)
                            .frame(width: 38, height: 24)
                            .help("Choose an icon colour.")
                    }
                }
                .labelsHidden()
                .accessibilityElement(children: .contain)
            }
            if icon.style == .character && !icon.usesNativeEmojiColour {
                Picker("Font", selection: $icon.font) {
                    ForEach(fonts, id: \.self) { name in Text(name).tag(name) }
                }
            }
        }
    }
}
