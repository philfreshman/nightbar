import AppKit

@MainActor
extension RGBColour {
    /// Converts the picker colour to the sRGB values used in preferences.
    init?(sRGB colour: NSColor) {
        guard let converted = colour.usingColorSpace(.sRGB) else { return nil }
        self.init(
            red: Float(converted.redComponent), green: Float(converted.greenComponent),
            blue: Float(converted.blueComponent)
        )
    }

    var sRGBColor: NSColor {
        NSColor(srgbRed: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: 1)
    }

    /// Returns RGB components in the destination space, or the original sRGB components if
    /// that space is not RGB or conversion fails.
    func components(in colourSpace: NSColorSpace) -> SIMD3<Float> {
        guard colourSpace.colorSpaceModel == .rgb, let colour = sRGBColor.usingColorSpace(colourSpace)
        else { return SIMD3(red, green, blue) }
        return SIMD3(Float(colour.redComponent), Float(colour.greenComponent), Float(colour.blueComponent))
    }
}

@MainActor
extension MenuBarColours {
    /// The targets for a screen's backdrop filters. Keep the original matrix endpoints for
    /// black with white text, even if a particular display profile shifts its black or white.
    func backdropTargets(in colourSpace: NSColorSpace) -> (background: SIMD3<Float>, text: SIMD3<Float>) {
        let text = effectiveText
        if background == .black && text == .white {
            return (.zero, SIMD3(repeating: 1))
        }
        return (background.components(in: colourSpace), text.components(in: colourSpace))
    }
}
