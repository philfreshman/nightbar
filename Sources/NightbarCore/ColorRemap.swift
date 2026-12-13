/// Maps one colour channel to `gain × value + offset`, kept between 0 and 1 in the final output.
struct ColorRemap: Equatable, Sendable {
    let gain: Float
    let offset: Float

    /// The new value of one colour channel, from 0 to 1.
    func apply(_ value: Float) -> Float {
        min(max(gain * value + offset, 0), 1)
    }

    /// The remap as a 4 × 5 colour matrix, row by row: red, green, blue, alpha. Alpha stays as is.
    var matrix: [Float] {
        Self.matrix(red: self, green: self, blue: self)
    }

    private static func matrix(red: Self, green: Self, blue: Self) -> [Float] {
        [
            red.gain, 0, 0, 0, red.offset,
            0, green.gain, 0, 0, green.offset,
            0, 0, blue.gain, 0, blue.offset,
            0, 0, 0, 1, 0,
        ]
    }
}

extension ColorRemap {
    /// How far from the background, as a share of the way to the foreground, a value still turns
    /// black. A background a little off the one Nightbar expects then still looks black instead
    /// of dark grey.
    static let backgroundTolerance: Float = 0.05

    /// A converted channel at 0 or 1 may be slightly off the endpoint. Allow rounding error
    /// well below one 8-bit colour step (1/255).
    private static let edgeTolerance: Float = 0.00001

    /// Maps `background` to zero and `foreground` to one. With a nonzero tolerance, values
    /// within that share of the way from background to foreground become zero when clamped.
    ///
    /// macOS draws the faint parts of icons, such as missing Wi-Fi bars, quiet speaker waves or
    /// the empty part of the battery, as the foreground at part strength over the background. A
    /// part drawn at 30 % of the way from the background to the foreground keeps that share
    /// between the new colours, less any background tolerance.
    init(background: Float, foreground: Float, tolerance: Float = Self.backgroundTolerance) {
        let black = background + tolerance * (foreground - background)
        gain = 1 / (foreground - black)
        offset = -black * gain
    }

    /// Maps one menu bar row to its target RGB colours with a single matrix. Core Animation
    /// clamps only the final output, so a channel can keep the background tolerance only if
    /// the offset pushes its target background out of range, where it is clamped back to the edge.
    static func matrix(
        background: Float, foreground: Float, targetBackground: SIMD3<Float>, targetText: SIMD3<Float>
    ) -> [Float] {
        let withTolerance = Self(background: background, foreground: foreground)
        let withoutTolerance = Self(background: background, foreground: foreground, tolerance: 0)

        func channel(_ background: Float, _ text: Float) -> Self {
            let difference = text - background
            let clampsAtBackground =
                (abs(background) <= edgeTolerance && difference > 0)
                || (abs(1 - background) <= edgeTolerance && difference < 0)
            let normalise = clampsAtBackground ? withTolerance : withoutTolerance
            return Self(gain: difference * normalise.gain, offset: background + difference * normalise.offset)
        }

        return matrix(
            red: channel(targetBackground.x, targetText.x),
            green: channel(targetBackground.y, targetText.y),
            blue: channel(targetBackground.z, targetText.z)
        )
    }
}
