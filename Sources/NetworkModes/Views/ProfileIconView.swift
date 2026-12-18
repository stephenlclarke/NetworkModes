import SwiftUI
import NetworkModesCore

extension IconColour {
    var swiftUIColor: Color { Color(red: red, green: green, blue: blue) }
}

struct ProfileIconView: View {
    let icon: ProfileIcon
    var size: CGFloat = 24

    var body: some View {
        Group {
            if icon.style == .symbol {
                Image(systemName: icon.symbol).renderingMode(.original)
                    .font(.system(size: size))
            } else {
                Text(icon.character)
                    .font(icon.font == "System" ? .system(size: size) : .custom(icon.font, size: size))
            }
        }
        .foregroundStyle(icon.colour.swiftUIColor)
        .accessibilityLabel(icon.style == .symbol ? icon.symbol : icon.character)
    }
}
