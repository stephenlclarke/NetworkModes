import XCTest
@testable import NetworkModesCore

final class IconTests: XCTestCase {
    func testEmojiFontGlyphAndColourRoundTrip() throws {
        let colour = IconColour(red: 0.8, green: 0.2, blue: 0.4)
        for glyph in ["☕", "✈", "\u{F023}", "👩‍💻", "🏴‍☠️"] {
            let icon = ProfileIcon(style: .character, symbol: "airplane", character: glyph, font: "Menlo", colour: colour)
            var library = ProfileLibrary(home: .publicMode)
            let profile = SecurityProfile(name: "Travel", settings: .publicMode, icon: icon)
            try library.save(profile)
            XCTAssertEqual(try library.duplicate(profile.id).icon, icon)
            let data = try JSONEncoder().encode(profile)
            XCTAssertEqual(try JSONDecoder().decode(SecurityProfile.self, from: data).icon, icon)
            XCTAssertEqual(try icon.validated(), icon)
        }
        XCTAssertEqual(ProfileIcon.home.symbol, "house")
        XCTAssertEqual(ProfileIcon.publicMode.symbol, "shield")
        XCTAssertEqual(ProfileIcon.Style.allCases.count, 2)
    }

    func testOlderProfilesGetIconsWithoutChangingSettings() throws {
        for settings in [SecuritySettings.publicMode, SecuritySettings(
            firewallEnabled: true, blockIncoming: false, stealthMode: false,
            displayMinutes: (10, 0), screenSaverSeconds: 10800,
            password: (nil, nil), powerRuleEnabled: true
        )] {
            var data = try JSONSerialization.jsonObject(with: JSONEncoder().encode(SecurityProfile(name: "Old", settings: settings))) as! [String: Any]
            data.removeValue(forKey: "icon")
            let decoded = try JSONDecoder().decode(SecurityProfile.self, from: JSONSerialization.data(withJSONObject: data))
            XCTAssertEqual(decoded.settings, settings)
            XCTAssertEqual(decoded.icon, settings.blockIncoming ? .publicMode : .home)
        }
    }

    func testOlderTwoCharacterIconsKeepTheFirstGlyph() throws {
        for character in ["🏴‍☠️★", " 🏴‍☠️"] {
            let icon = ProfileIcon(style: .character, character: character, font: "Menlo", colour: .blue)
            let profile = SecurityProfile(name: "Travel", settings: .publicMode, icon: icon)
            let data = try JSONEncoder().encode(profile)
            let restored = try JSONDecoder().decode(SecurityProfile.self, from: data).validated()

            XCTAssertEqual(restored.icon.character, "🏴‍☠️")
            XCTAssertEqual(restored.icon.font, icon.font)
            XCTAssertEqual(restored.icon.colour, icon.colour)
            XCTAssertEqual(restored.settings, profile.settings)
        }
    }

    func testInvalidGlyphsAndColourValuesAreRejected() {
        var icon = ProfileIcon()
        for character in ["", "  ", "◆★", "🏴‍☠️🏠", "three", "\n", "\u{0}", "\u{7F}"] {
            icon.character = character
            XCTAssertThrowsError(try icon.validated())
        }
        icon = ProfileIcon(); icon.symbol = "not-a-symbol"
        XCTAssertThrowsError(try icon.validated())
        icon = ProfileIcon(); icon.font = ""
        XCTAssertThrowsError(try icon.validated())
        icon.font = String(repeating: "x", count: 161)
        XCTAssertThrowsError(try icon.validated())
        icon.font = "bad\nfont"
        XCTAssertThrowsError(try icon.validated())
        for value in [-0.1, 1.1, Double.infinity, Double.nan] {
            icon = ProfileIcon(); icon.colour.red = value
            XCTAssertThrowsError(try icon.validated())
        }
        XCTAssertTrue(IconColour.blue.isValid)
        XCTAssertTrue(IconColour.teal.isValid)
    }
}
