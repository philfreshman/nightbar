import AppKit
import Testing

@testable import NightbarCore

/// Draws hard menu bar icons the way macOS draws them over Nightbar's strip, remaps them like the
/// contrast layer does, and checks they look as if macOS had drawn them in the chosen colours.
///
/// Run `swift test --attachments-path <folder>` to save each case as a picture: what macOS
/// draws, what Nightbar shows, and the icons drawn directly in the target colours.
@MainActor
struct IconLegibilityTests {
    /// Allowed error as a share of the distance from background to text when a channel clamps
    /// near the background (see `ColorRemap.backgroundTolerance`).
    private nonisolated static let clampingLimit: Float = 0.06

    /// Without clamping, the per-pixel gradient still differs from the row-centre grey used by
    /// each matrix. Blue and gold measured at most 0.005682 across all four shadings; 0.008
    /// leaves a small margin.
    private nonisolated static let unclampedLimit: Float = 0.008

    private nonisolated static let shadings: [(String, MenuBarShading)] = [
        ("dark", .darkMenuBar), ("light", .lightMenuBar),
        ("reduced-transparency-dark", .reducedTransparencyDarkMenuBar),
        ("reduced-transparency-light", .reducedTransparencyLightMenuBar),
    ]

    private struct Palette: Sendable {
        let name: String
        let colours: MenuBarColours
        let limit: Float
    }

    private nonisolated static let palettes: [Palette] = [
        Palette(name: "standard", colours: .standard, limit: clampingLimit),
        Palette(
            name: "blue-auto",
            colours: MenuBarColours(background: RGBColour(red: 0.2, green: 0.4, blue: 0.8), text: nil),
            limit: unclampedLimit
        ),
        Palette(
            name: "gold-auto",
            colours: MenuBarColours(background: RGBColour(red: 0.95, green: 0.85, blue: 0.4), text: nil),
            limit: unclampedLimit
        ),
        Palette(
            name: "custom-text",
            colours: MenuBarColours(
                background: RGBColour(red: 0, green: 0.4, blue: 1), text: RGBColour(red: 1, green: 0.8, blue: 0.1)),
            limit: clampingLimit
        ),
    ]

    /// Guards the other tests: an icon that draws nothing would pass them. Wi-Fi without bars
    /// draws only faint parts, at about 0.3.
    @Test func everyIconDraws() throws {
        let sheet = try IconSheet()

        for cell in sheet.symbolCells {
            #expect(sheet.maxCoverage(in: cell) > 0.25, "\(cell.name) draws nothing")
        }
    }

    @Test(arguments: shadings, palettes)
    private func iconsKeepCoverageInTheChosenColours(variant: (name: String, shading: MenuBarShading), palette: Palette)
        throws
    {
        let sheet = try IconSheet()
        let targets = palette.colours.backdropTargets(in: .sRGB)
        let range = targets.text - targets.background
        try #require(
            range.x != 0 && range.y != 0 && range.z != 0, "Each channel needs two endpoints to measure coverage.")
        let drawn = sheet.drawnByMacOS(variant.shading)
        let shown = sheet.remapped(drawn, with: variant.shading, background: targets.background, text: targets.text)
        let reference = sheet.coverage.map { targets.background + range * $0 }

        let worst = try #require(
            shown.indices.map { index in
                let strengthError = (shown[index] - reference[index]) / range
                return (index, max(abs(strengthError.x), abs(strengthError.y), abs(strengthError.z)))
            }.max { $0.1 < $1.1 })
        #expect(
            worst.1 <= palette.limit,
            "\(sheet.name(at: worst.0 % sheet.width)) shows \(shown[worst.0]) instead of \(reference[worst.0]) at x \(worst.0 % sheet.width), y \(worst.0 / sheet.width)"
        )
        try record(
            sheet, drawn: drawn, comparison: (shown, reference), named: "\(palette.name)-\(variant.name)-menu-bar")
    }

    /// macOS's grey may come out a little lighter or darker than Nightbar expects, for example
    /// on another screen. The background must still turn black, not dark grey.
    @Test(arguments: [
        (
            "dark", MenuBarShading.darkMenuBar,
            MenuBarShading(topBackground: 0.03, bottomBackground: 0.03, foreground: 0.9)
        ),
        (
            "reduced-transparency-darker", MenuBarShading.reducedTransparencyDarkMenuBar,
            MenuBarShading(topBackground: 0.11, bottomBackground: 0.11, foreground: 1)
        ),
        (
            "reduced-transparency-lighter", MenuBarShading.reducedTransparencyDarkMenuBar,
            MenuBarShading(topBackground: 0.14, bottomBackground: 0.14, foreground: 1)
        ),
        (
            "reduced-transparency-light-darker", MenuBarShading.reducedTransparencyLightMenuBar,
            MenuBarShading(topBackground: 0.84, bottomBackground: 0.84, foreground: 0)
        ),
        (
            "reduced-transparency-light-lighter", MenuBarShading.reducedTransparencyLightMenuBar,
            MenuBarShading(topBackground: 0.87, bottomBackground: 0.87, foreground: 0)
        ),
        (
            "light-darker", MenuBarShading.lightMenuBar,
            MenuBarShading(topBackground: 0.435, bottomBackground: 0.28, foreground: 0)
        ),
        (
            "light-lighter", MenuBarShading.lightMenuBar,
            MenuBarShading(topBackground: 0.465, bottomBackground: 0.3, foreground: 0)
        ),
    ])
    func backgroundStaysBlackWhenGreyIsSlightlyOff(name: String, expected: MenuBarShading, actual: MenuBarShading)
        throws
    {
        let sheet = try IconSheet()

        let drawn = sheet.drawnByMacOS(actual)
        let shown = sheet.remapped(drawn, with: expected, background: .zero, text: SIMD3(repeating: 1))

        let background = shown.indices.filter { sheet.coverage[$0] == 0 }
        #expect(background.allSatisfy { shown[$0] == .zero })
        let reference = sheet.coverage.map { SIMD3(repeating: $0) }
        try record(sheet, drawn: drawn, comparison: (shown, reference), named: "\(name)-off-grey")
    }

    /// Saves what macOS draws, what Nightbar shows and the direct colour reference, one above the other.
    private func record(
        _ sheet: IconSheet, drawn: [Float], comparison: (shown: [SIMD3<Float>], reference: [SIMD3<Float>]),
        named name: String
    ) throws {
        let rows = drawn.map { SIMD3(repeating: $0) } + comparison.shown + comparison.reference
        let pixels = rows.flatMap { [$0.x, $0.y, $0.z].map { UInt8(($0 * 255).rounded()) } }
        let image = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: sheet.width, pixelsHigh: sheet.height * 3,
                bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: sheet.width * 3, bitsPerPixel: 24))
        try #require(image.bitmapData).update(from: pixels, count: pixels.count)
        let png = try #require(image.representation(using: .png, properties: [:]))
        Attachment.record(png, named: "\(name).png")
    }
}
