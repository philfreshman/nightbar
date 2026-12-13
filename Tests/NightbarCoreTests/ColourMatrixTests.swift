import AppKit
import Testing

@testable import NightbarCore

struct ColourMatrixTests {
    private static let shadings: [MenuBarShading] = [
        .darkMenuBar, .lightMenuBar, .reducedTransparencyDarkMenuBar, .reducedTransparencyLightMenuBar,
    ]

    @Test(arguments: shadings)
    func mapsEveryRowAndKeepsPartStrength(shading: MenuBarShading) {
        let background = SIMD3<Float>(0.2, 0.4, 0.8)
        let text = SIMD3<Float>(repeating: 1)
        let matrices = shading.matrices(rowCount: 24, targetBackground: background, targetText: text)

        #expect(matrices.count == 24)
        for (row, values) in matrices.enumerated() {
            let matrix = BackdropMatrix(values: values)
            let grey = shading.background(at: (Float(row) + 0.5) / 24)
            let part = grey + 0.3 * (shading.foreground - grey)
            expectClose(matrix.rgb(forGrey: grey), to: background)
            expectClose(matrix.rgb(forGrey: shading.foreground), to: text)
            expectClose(matrix.rgb(forGrey: part), to: background + 0.3 * (text - background))
        }
    }

    @MainActor
    @Test(arguments: shadings, [1, 4, 24])
    func standardColoursKeepTheOriginalMatrices(shading: MenuBarShading, rowCount: Int) {
        for colourSpace: NSColorSpace in [.sRGB, .displayP3] {
            let targets = MenuBarColours.standard.backdropTargets(in: colourSpace)
            let matrices = shading.matrices(
                rowCount: rowCount, targetBackground: targets.background, targetText: targets.text)

            let reference = (0..<rowCount).map { row in
                let middle = (Float(row) + 0.5) / Float(rowCount)
                return legacyMatrix(background: shading.background(at: middle), foreground: shading.foreground)
            }
            #expect(matrices == reference)
        }
    }

    @Test(arguments: shadings, [Float(0), 1])
    func retainsToleranceOnlyInChannelsThatClampTowardTheBackground(shading: MenuBarShading, text: Float) {
        let grey = shading.background(at: 0.5)
        let background = SIMD3<Float>(0, 0.4, 1)
        let targetText = SIMD3(repeating: text)
        let values = shading.matrices(rowCount: 1, targetBackground: background, targetText: targetText)[0]
        let matrix = BackdropMatrix(values: values)
        let strength = ColorRemap.backgroundTolerance / 2
        let nearBackground = grey + strength * (shading.foreground - grey)
        let result = matrix.rgb(forGrey: nearBackground)

        expectClose(matrix.rgb(forGrey: grey), to: background)
        expectClose(matrix.rgb(forGrey: shading.foreground), to: targetText)
        expectClose(result, to: SIMD3(0, 0.4 + strength * (text - 0.4), 1))
    }

    @MainActor
    @Test func convertedColoursMatchSRGBAndDisplayP3() {
        let colour = RGBColour(red: 0.2, green: 0.4, blue: 0.8)

        #expect(colour.components(in: .sRGB) == SIMD3(0.2, 0.4, 0.8))
        expectClose(colour.components(in: .displayP3), to: SIMD3(0.2499, 0.3952, 0.7736), tolerance: 0.002)
    }

    /// The original black-and-white matrix, with its own fixed tolerance as a compatibility reference.
    private func legacyMatrix(background: Float, foreground: Float) -> [Float] {
        let black = background + 0.05 * (foreground - background)
        let gain = 1 / (foreground - black)
        let offset = -black * gain
        return [
            gain, 0, 0, 0, offset,
            0, gain, 0, 0, offset,
            0, 0, gain, 0, offset,
            0, 0, 0, 1, 0,
        ]
    }

    private func expectClose(_ actual: SIMD3<Float>, to expected: SIMD3<Float>, tolerance: Float = 0.0001) {
        for channel in 0..<3 {
            #expect(abs(actual[channel] - expected[channel]) < tolerance)
        }
    }
}
