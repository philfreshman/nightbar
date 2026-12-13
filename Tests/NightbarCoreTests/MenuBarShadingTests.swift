import Testing

@testable import NightbarCore

struct MenuBarShadingTests {
    private let white = SIMD3<Float>(repeating: 1)

    @Test func picksShadingForMenuBarAppearance() {
        #expect(MenuBarShading.forMenuBar(isDark: true, isTransparencyReduced: false) == .darkMenuBar)
        #expect(MenuBarShading.forMenuBar(isDark: false, isTransparencyReduced: false) == .lightMenuBar)
    }

    @Test func picksSolidGreyShadingWhenTransparencyIsReduced() {
        #expect(MenuBarShading.forMenuBar(isDark: true, isTransparencyReduced: true) == .reducedTransparencyDarkMenuBar)
        #expect(
            MenuBarShading.forMenuBar(isDark: false, isTransparencyReduced: true) == .reducedTransparencyLightMenuBar)
    }

    @Test func reducedTransparencyGreyTurnsBlackAndTextWhite() {
        let values = MenuBarShading.reducedTransparencyDarkMenuBar.matrices(
            rowCount: 1, targetBackground: .zero, targetText: white)[0]
        let matrix = BackdropMatrix(values: values)

        #expect(matrix.rgb(forGrey: 0.125) == .zero)
        #expect(abs(matrix.rgb(forGrey: 1).x - 1) < 0.0001)
    }

    @Test func lightBackgroundFadesFromTopToBottom() {
        let shading = MenuBarShading.lightMenuBar

        #expect(shading.background(at: 0) == 0.45)
        #expect(abs(shading.background(at: 0.5) - 0.37) < 0.0001)
        #expect(shading.background(at: 1) == 0.29)
    }

    @Test func givesOneMatrixPerRowForTheBackgroundAtItsMiddle() {
        let shading = MenuBarShading.lightMenuBar

        let matrices = shading.matrices(rowCount: 4, targetBackground: .zero, targetText: white)

        #expect(matrices.count == 4)
        #expect(
            matrices[0]
                == ColorRemap.matrix(
                    background: shading.background(at: 0.125), foreground: 0, targetBackground: .zero, targetText: white
                ))
        #expect(
            matrices[3]
                == ColorRemap.matrix(
                    background: shading.background(at: 0.875), foreground: 0, targetBackground: .zero, targetText: white
                ))
    }

    @Test func darkMenuBarRowsHaveTheSameMatrix() {
        let matrices = MenuBarShading.darkMenuBar.matrices(rowCount: 24, targetBackground: .zero, targetText: white)

        #expect(Set(matrices).count == 1)
    }

    /// Greys of the battery icon, from 0 to 255, as macOS drew it with Reduce Transparency on in
    /// dark and in light mode: the solid part, the outline and the empty part.
    @Test(arguments: [(243, 19), (233, 33), (93, 162)])
    func reducedTransparencyIconsLookTheSameInDarkAndLightMode(dark: Float, light: Float) {
        let modes = [
            (MenuBarShading.reducedTransparencyDarkMenuBar, dark),
            (MenuBarShading.reducedTransparencyLightMenuBar, light),
        ]
        let shown = modes.map { shading, grey in
            let values = shading.matrices(rowCount: 1, targetBackground: .zero, targetText: white)[0]
            return BackdropMatrix(values: values).rgb(forGrey: grey / 255).x
        }

        #expect(abs(shown[0] - shown[1]) < 0.07)
    }
}
