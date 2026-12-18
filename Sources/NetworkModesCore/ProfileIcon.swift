import Foundation

public struct IconColour: Codable, Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public static let blue = IconColour(red: 0.12, green: 0.45, blue: 0.96)
    public static let teal = IconColour(red: 0, green: 0.65, blue: 0.63)

    public var isValid: Bool { [red, green, blue].allSatisfy { $0.isFinite && (0...1).contains($0) } }
}

public struct ProfileIcon: Codable, Equatable, Sendable {
    public enum Style: String, Codable, CaseIterable, Sendable { case symbol, character }

    public var style: Style
    public var symbol: String
    public var character: String
    public var font: String
    public var colour: IconColour

    public static let symbols = ["house", "shield", "lock", "wifi", "briefcase", "airplane", "globe",
                                 "building.2", "cup.and.saucer", "network", "server.rack", "car",
                                 "person.2", "star", "moon", "sun.max", "bolt", "leaf", "key", "antenna.radiowaves.left.and.right", "questionmark.shield"]

    public init(style: Style = .symbol, symbol: String = "shield", character: String = "🛡️",
                font: String = "System", colour: IconColour = .teal) {
        self.style = style
        self.symbol = symbol
        self.character = character
        self.font = font
        self.colour = colour
    }

    public static let home = ProfileIcon(symbol: "house", character: "🏠", colour: .blue)
    public static let publicMode = ProfileIcon()

    public func validated() throws -> Self {
        guard Self.symbols.contains(symbol), !character.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              character.count <= 2, !font.isEmpty, font.count <= 160,
              !character.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }),
              !font.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }), colour.isValid
        else { throw ModeError.invalidSettings }
        return self
    }
}
