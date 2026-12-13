import AppKit
import Testing

@testable import NightbarCore

@MainActor
struct MenuBarAppearanceTests {
    @MainActor
    private final class SystemAppearance {
        var isDark = false
    }

    @Test(arguments: [true, false])
    func solidMenuBarUsesSystemAppearanceWhenWallpaperTintDisagrees(isSystemDark: Bool) {
        let overlay = MenuBarOverlay(systemIsDark: { isSystemDark })
        overlay.isMenuBarTintDark = !isSystemDark
        overlay.isTransparencyReduced = true

        #expect(overlay.isMenuBarDark == isSystemDark)
        #expect(
            overlay.appearance.shading
                == (isSystemDark ? .reducedTransparencyDarkMenuBar : .reducedTransparencyLightMenuBar))

        overlay.isTransparencyReduced = false

        #expect(overlay.isMenuBarDark == !isSystemDark)
        #expect(overlay.appearance.shading == (isSystemDark ? .lightMenuBar : .darkMenuBar))
    }

    @Test func readsSystemAppearanceWithoutWaitingForNotification() {
        let systemAppearance = SystemAppearance()
        let overlay = MenuBarOverlay(systemIsDark: { systemAppearance.isDark })
        overlay.isTransparencyReduced = true

        #expect(overlay.isMenuBarDark == false)
        systemAppearance.isDark = true
        #expect(overlay.isMenuBarDark == true)
        #expect(overlay.appearance.shading == .reducedTransparencyDarkMenuBar)
    }

    @Test func solidDarkMenuBarUsesTheSavedDarkColourInItsMatrix() throws {
        let suiteName = "MenuBarAppearanceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let overlay = MenuBarOverlay(defaults: defaults, systemIsDark: { true })
        let dark = MenuBarColours(background: RGBColour(red: 0.2, green: 0.4, blue: 0.8), text: nil)
        overlay.setColours(dark, forDark: true)
        overlay.isMenuBarTintDark = false
        overlay.isTransparencyReduced = true

        let appearance = overlay.appearance
        let targets = appearance.colours.backdropTargets(in: .displayP3)
        let matrix = appearance.shading.matrices(
            rowCount: 1, targetBackground: targets.background, targetText: targets.text)[0]
        let expected = SIMD3<Float>(0.2499, 0.3952, 0.7736)
        for channel in 0..<3 {
            let result = matrix[channel * 6] * 0.125 + matrix[channel * 5 + 4]
            #expect(abs(result - expected[channel]) < 0.002)
        }
    }
}
