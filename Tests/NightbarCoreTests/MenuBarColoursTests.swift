import Foundation
import Testing

@testable import NightbarCore

struct MenuBarColoursTests {
    @Test func clampsChannelsAndTreatsNaNAsZero() {
        let colour = RGBColour(red: 1.2, green: -0.1, blue: .nan)

        #expect(colour == RGBColour(red: 1, green: 0, blue: 0))
    }

    @Test func standardIsBlackWithAutomaticWhiteText() {
        let colours = MenuBarColours.standard

        #expect(colours.background == .black)
        #expect(colours.text == nil)
        #expect(colours.effectiveText == .white)
    }

    @Test(arguments: [
        (RGBColour(red: 1, green: 1, blue: 0), RGBColour.black),
        (RGBColour(red: 0, green: 0, blue: 0.5), .white),
        (.black, .white),
        (.white, .black),
        (RGBColour(red: 0.45, green: 0.45, blue: 0.45), .white),
        (RGBColour(red: 0.47, green: 0.47, blue: 0.47), .black),
    ])
    func automaticTextPicksHigherContrast(background: RGBColour, expected: RGBColour) {
        #expect(MenuBarColours(background: background, text: nil).effectiveText == expected)
    }

    @Test func explicitTextOverridesAutomaticContrast() {
        let text = RGBColour(red: 0.1, green: 0.2, blue: 0.3)

        #expect(MenuBarColours(background: .black, text: text).effectiveText == text)
    }
}

@MainActor
struct MenuBarColoursPersistenceTests {
    @Test func missingColoursUseStandardForBothAppearances() throws {
        try withDefaults { defaults in
            let overlay = MenuBarOverlay(defaults: defaults)

            #expect(overlay.colours(forDark: true) == .standard)
            #expect(overlay.colours(forDark: false) == .standard)
        }
    }

    @Test func savesAndLoadsColoursSeparatelyForEachAppearance() throws {
        try withDefaults { defaults in
            let writer = MenuBarOverlay(defaults: defaults)
            let dark = MenuBarColours(background: RGBColour(red: 0.2, green: 0.4, blue: 0.8), text: .white)
            let light = MenuBarColours(background: .white, text: nil)

            writer.setColours(dark, forDark: true)
            #expect(writer.colours(forDark: false) == .standard)
            writer.setColours(light, forDark: false)

            let reader = MenuBarOverlay(defaults: defaults)
            #expect(reader.colours(forDark: true) == dark)
            #expect(reader.colours(forDark: false) == light)
        }
    }

    @Test(arguments: ["not JSON", #"{"background":{"red":2,"green":0,"blue":0}}"#])
    func unreadableColoursUseStandard(payload: String) throws {
        try withDefaults { defaults in
            defaults.set(Data(payload.utf8), forKey: "menuBarColours.dark")
            defaults.set(Data(payload.utf8), forKey: "menuBarColours.light")

            let overlay = MenuBarOverlay(defaults: defaults)
            #expect(overlay.colours(forDark: true) == .standard)
            #expect(overlay.colours(forDark: false) == .standard)
        }
    }

    private func withDefaults(_ test: (UserDefaults) -> Void) throws {
        let suiteName = "MenuBarColoursPersistenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        test(defaults)
    }
}
