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
        #expect(overlay.shading == (isSystemDark ? .reducedTransparencyDarkMenuBar : .reducedTransparencyLightMenuBar))

        overlay.isTransparencyReduced = false

        #expect(overlay.isMenuBarDark == !isSystemDark)
        #expect(overlay.shading == (isSystemDark ? .lightMenuBar : .darkMenuBar))
    }

    @Test func readsSystemAppearanceWithoutWaitingForNotification() {
        let systemAppearance = SystemAppearance()
        let overlay = MenuBarOverlay(systemIsDark: { systemAppearance.isDark })
        overlay.isTransparencyReduced = true

        #expect(overlay.isMenuBarDark == false)
        systemAppearance.isDark = true
        #expect(overlay.isMenuBarDark == true)
        #expect(overlay.shading == .reducedTransparencyDarkMenuBar)
    }
}
