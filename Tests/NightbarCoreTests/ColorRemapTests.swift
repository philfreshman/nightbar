import Testing

@testable import NightbarCore

struct ColorRemapTests {
    private let tolerance = ColorRemap.backgroundTolerance

    @Test(arguments: [(Float(0), Float(0.9)), (0.45, 0), (0.29, 0)])
    func turnsBackgroundBlackAndForegroundWhite(background: Float, foreground: Float) {
        let remap = standardMatrix(background: background, foreground: foreground)

        #expect(remap.rgb(forGrey: background) == .zero)
        #expect(abs(remap.rgb(forGrey: foreground).x - 1) < 0.0001)
    }

    /// A part drawn at some strength between background and foreground keeps that strength, less
    /// the share near the background that turns black.
    @Test(arguments: [Float(0.1), 0.27, 0.3, 0.5, 0.75])
    func keepsPartStrength(strength: Float) {
        for (background, foreground): (Float, Float) in [(0, 0.9), (0.45, 0), (0.29, 0)] {
            let remap = standardMatrix(background: background, foreground: foreground)
            let value = background + strength * (foreground - background)

            #expect(abs(remap.rgb(forGrey: value).x - (strength - tolerance) / (1 - tolerance)) < 0.0001)
        }
    }

    @Test func turnsValuesNearTheBackgroundBlack() {
        let remap = standardMatrix(background: 0.45, foreground: 0)

        #expect(remap.rgb(forGrey: 0.45 * (1 - tolerance)) == .zero)
        #expect(remap.rgb(forGrey: 0.5) == .zero)
    }

    @Test func matrixAppliesRemapToColourChannelsAndKeepsAlpha() {
        let matrix = ColorRemap.matrix(
            background: 0.5, foreground: 0, targetBackground: SIMD3(0.5, 0.5, 0.5), targetText: SIMD3(0.75, 0, 0.25)
        )

        #expect(
            matrix == [
                -0.5, 0, 0, 0, 0.75,
                0, 1, 0, 0, 0,
                0, 0, 0.5, 0, 0.25,
                0, 0, 0, 1, 0,
            ])
    }

    private func standardMatrix(background: Float, foreground: Float) -> BackdropMatrix {
        BackdropMatrix(
            values: ColorRemap.matrix(
                background: background, foreground: foreground, targetBackground: .zero, targetText: SIMD3(repeating: 1)
            ))
    }
}
