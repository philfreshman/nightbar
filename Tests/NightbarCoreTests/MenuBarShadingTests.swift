import Testing

@testable import NightbarCore

struct MenuBarShadingTests {
    @Test func picksShadingForMenuBarAppearance() {
        #expect(MenuBarShading.forMenuBar(isDark: true) == .darkMenuBar)
        #expect(MenuBarShading.forMenuBar(isDark: false) == .lightMenuBar)
    }

    @Test func lightBackgroundFadesFromTopToBottom() {
        let shading = MenuBarShading.lightMenuBar

        #expect(shading.background(at: 0) == 0.45)
        #expect(abs(shading.background(at: 0.5) - 0.37) < 0.0001)
        #expect(shading.background(at: 1) == 0.29)
    }

    @Test func givesOneRemapPerRowForTheBackgroundAtItsMiddle() {
        let shading = MenuBarShading.lightMenuBar

        let remaps = shading.remaps(rowCount: 4)

        #expect(remaps.count == 4)
        #expect(remaps[0] == ColorRemap(background: shading.background(at: 0.125), foreground: 0))
        #expect(remaps[3] == ColorRemap(background: shading.background(at: 0.875), foreground: 0))
    }

    @Test func darkMenuBarRowsShareOneRemap() {
        let remaps = MenuBarShading.darkMenuBar.remaps(rowCount: 24)

        #expect(Set(remaps.map(\.gain)).count == 1)
        #expect(Set(remaps.map(\.offset)).count == 1)
    }
}
