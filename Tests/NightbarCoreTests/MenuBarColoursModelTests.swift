import AppKit
import Testing

@testable import NightbarCore

@MainActor
struct MenuBarColoursModelTests {
    private final class CountingDefaults: UserDefaults {
        private(set) var writes = 0

        override func set(_ value: Any?, forKey defaultName: String) {
            writes += 1
            super.set(value, forKey: defaultName)
        }
    }

    private let blue = RGBColour(red: 0.2, green: 0.4, blue: 0.8)
    private let yellow = RGBColour(red: 1, green: 1, blue: 0)

    @Test func loadsAndPersistsEditsForEachAppearanceIndependently() throws {
        try withOverlay { overlay in
            let dark = MenuBarColours(background: blue, text: .white)
            overlay.setColours(dark, forDark: true)
            let model = MenuBarColoursModel(overlay: overlay)

            #expect(model.colours(for: .dark) == dark)
            #expect(model.colours(for: .light) == .standard)

            model.setBackground(yellow, for: .light)
            model.setText(.black, for: .dark)

            let reopened = MenuBarColoursModel(overlay: overlay)
            #expect(reopened.colours(for: .light) == MenuBarColours(background: yellow, text: nil))
            #expect(reopened.colours(for: .dark) == MenuBarColours(background: blue, text: .black))
        }
    }

    @Test func manualTextStartsAtTheAutomaticColour() throws {
        try withOverlay { overlay in
            let model = MenuBarColoursModel(overlay: overlay)
            model.setBackground(yellow, for: .light)
            #expect(model.colours(for: .light).effectiveText == .black)
            model.setText(.white, for: .light)
            #expect(model.colours(for: .light).text == nil)

            model.setAutomaticText(false, for: .light)
            #expect(model.colours(for: .light).text == .black)

            model.setBackground(.black, for: .light)
            #expect(model.colours(for: .light).effectiveText == .black)
            model.setAutomaticText(true, for: .light)
            #expect(model.colours(for: .light).text == nil)
            #expect(model.colours(for: .light).effectiveText == .white)
        }
    }

    @Test func reloadRefreshesAnExistingModelFromPreferences() throws {
        try withOverlay { overlay in
            let model = MenuBarColoursModel(overlay: overlay)
            let colours = MenuBarColours(background: blue, text: .black)
            overlay.setColours(colours, forDark: true)
            #expect(model.colours(for: .dark) == .standard)

            model.reload()

            #expect(model.colours(for: .dark) == colours)
        }
    }

    @Test func identicalColoursAreNotSavedAgain() throws {
        let suiteName = "MenuBarColoursModelTests.\(UUID().uuidString)"
        let defaults = try #require(CountingDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let overlay = MenuBarOverlay(defaults: defaults, systemIsDark: { true })
        let model = MenuBarColoursModel(overlay: overlay)

        model.setBackground(blue, for: .dark)
        #expect(defaults.writes == 1)

        model.setBackground(blue, for: .dark)
        #expect(defaults.writes == 1)
    }

    @Test func resetsOnlyTheSelectedAppearance() throws {
        try withOverlay { overlay in
            let model = MenuBarColoursModel(overlay: overlay)
            model.setBackground(blue, for: .dark)
            model.setBackground(yellow, for: .light)
            model.setAutomaticText(false, for: .dark)

            model.reset(.dark)

            #expect(model.colours(for: .dark) == .standard)
            #expect(overlay.colours(forDark: true) == .standard)
            #expect(model.colours(for: .light).background == yellow)
        }
    }

    @Test func followsTintReduceTransparencyAndTheEnabledSwitch() throws {
        try withOverlay { overlay in
            overlay.isTransparencyReduced = false
            overlay.isMenuBarTintDark = false
            let model = MenuBarColoursModel(overlay: overlay)

            #expect(model.activeVariant == .light)
            overlay.isMenuBarTintDark = true
            #expect(model.activeVariant == .dark)
            overlay.isMenuBarTintDark = false
            overlay.isTransparencyReduced = true
            #expect(model.activeVariant == .dark)
            overlay.isTransparencyReduced = false
            #expect(model.activeVariant == .light)

            #expect(model.isEnabled)
            overlay.isEnabled = false
            #expect(!model.isEnabled)
        }
    }

    @Test func convertsPickerColoursToSRGB() throws {
        let displayP3 = NSColor(displayP3Red: 0.2499, green: 0.3952, blue: 0.7736, alpha: 1)
        let colour = try #require(RGBColour(sRGB: displayP3))

        #expect(abs(colour.red - blue.red) < 0.002)
        #expect(abs(colour.green - blue.green) < 0.002)
        #expect(abs(colour.blue - blue.blue) < 0.002)
    }

    private func withOverlay(_ test: (MenuBarOverlay) -> Void) throws {
        let suiteName = "MenuBarColoursModelTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        test(MenuBarOverlay(defaults: defaults, systemIsDark: { true }))
    }
}
