import SwiftUI
import NetworkModesCore

extension IconColour {
    var swiftUIColor: Color { Color(red: red, green: green, blue: blue) }
}

struct ProfileIconView: View {
    let icon: ProfileIcon
    var size: CGFloat = 24
    var symbolSize: CGFloat = 19.5

    private var characterFont: Font {
        let scalars = icon.character.unicodeScalars
        let emoji = !scalars.contains("\u{FE0E}") && scalars.contains {
            $0.properties.isEmojiPresentation || $0 == "\u{FE0F}" || $0 == "\u{20E3}"
        }
        if emoji {
            return .custom("Apple Color Emoji", size: size * 1.15)
        }
        return icon.font == "System" ? .system(size: size) : .custom(icon.font, size: size)
    }

    var body: some View {
        Group {
            if icon.style == .symbol {
                Image(systemName: icon.symbol).renderingMode(.original)
                    .font(.system(size: symbolSize))
            } else {
                Text(icon.character)
                    .font(characterFont)
            }
        }
        .foregroundStyle(icon.colour.swiftUIColor)
        .accessibilityLabel(icon.style == .symbol ? icon.symbol : icon.character)
    }
}
