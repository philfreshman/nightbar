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
        for (row, matrix) in matrices.enumerated() {
            let grey = shading.background(at: (Float(row) + 0.5) / 24)
            let part = grey + 0.3 * (shading.foreground - grey)
            expectClose(output(matrix, grey), to: background)
            expectClose(output(matrix, shading.foreground), to: text)
            expectClose(output(matrix, part), to: background + 0.3 * (text - background))
        }
    }

    @MainActor
    @Test(arguments: shadings, [1, 4, 24])
    func standardColoursKeepTheOriginalMatrices(shading: MenuBarShading, rowCount: Int) {
        for colourSpace: NSColorSpace in [.sRGB, .displayP3] {
            let targets = MenuBarColours.standard.backdropTargets(in: colourSpace)
            let matrices = shading.matrices(
                rowCount: rowCount, targetBackground: targets.background, targetText: targets.text)

            #expect(matrices == shading.remaps(rowCount: rowCount).map(\.matrix))
        }
    }

    @Test(arguments: shadings, [Float(0), 1])
    func retainsToleranceOnlyInChannelsThatClampTowardTheBackground(shading: MenuBarShading, text: Float) {
        let grey = shading.background(at: 0.5)
        let background = SIMD3<Float>(0, 0.4, 1)
        let targetText = SIMD3(repeating: text)
        let matrix = shading.matrices(rowCount: 1, targetBackground: background, targetText: targetText)[0]
        let strength = ColorRemap.backgroundTolerance / 2
        let nearBackground = grey + strength * (shading.foreground - grey)
        let result = output(matrix, nearBackground)

        expectClose(output(matrix, grey), to: background)
        expectClose(output(matrix, shading.foreground), to: targetText)
        expectClose(result, to: SIMD3(0, 0.4 + strength * (text - 0.4), 1))
    }

    @MainActor
    @Test func convertedColoursMatchSRGBAndDisplayP3() {
        let colour = RGBColour(red: 0.2, green: 0.4, blue: 0.8)

        #expect(colour.components(in: .sRGB) == SIMD3(0.2, 0.4, 0.8))
        expectClose(colour.components(in: .displayP3), to: SIMD3(0.2499, 0.3952, 0.7736), tolerance: 0.002)
    }

    private func output(_ matrix: [Float], _ grey: Float) -> SIMD3<Float> {
        let input = [grey, grey, grey, 1, 1]
        func channel(at start: Int) -> Float {
            let value = zip(matrix[start..<start + 5], input).reduce(Float(0)) { $0 + $1.0 * $1.1 }
            return min(max(value, 0), 1)
        }
        return SIMD3(channel(at: 0), channel(at: 5), channel(at: 10))
    }

    private func expectClose(_ actual: SIMD3<Float>, to expected: SIMD3<Float>, tolerance: Float = 0.0001) {
        for channel in 0..<3 {
            #expect(abs(actual[channel] - expected[channel]) < tolerance)
        }
    }
}
