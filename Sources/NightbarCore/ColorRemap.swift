/// Changes every colour channel of the menu bar to `gain × value + offset`, kept between 0 and 1.
///
/// On a light wallpaper macOS lays a grey gradient over the black strip, and it may draw black
/// text. Windows cannot change either, so Nightbar redraws the menu bar through this remap: the
/// grey becomes black and the text becomes white (see `MenuBarShading`).
struct ColorRemap: Equatable {
    let gain: Float
    let offset: Float

    /// The new value of one colour channel, from 0 to 1.
    func apply(_ value: Float) -> Float {
        min(max(gain * value + offset, 0), 1)
    }

    /// The remap as a 4 × 5 colour matrix, row by row: red, green, blue, alpha. Alpha stays as is.
    var matrix: [Float] {
        [
            gain, 0, 0, 0, offset,
            0, gain, 0, 0, offset,
            0, 0, gain, 0, offset,
            0, 0, 0, 1, 0,
        ]
    }
}

extension ColorRemap {
    /// How far from the background, as a share of the way to the foreground, a value still turns
    /// black. A background a little off the one Nightbar expects then still looks black instead
    /// of dark grey.
    static let backgroundTolerance: Float = 0.05

    /// Turns `background` black and `foreground` white, and every value between them into the
    /// matching grey, without cutting any off.
    ///
    /// macOS draws the faint parts of icons, such as missing Wi-Fi bars, quiet speaker waves or
    /// the empty part of the battery, as the foreground at part strength over the background. A
    /// part drawn at 30 % of the way from the background to the foreground comes out at 30 %
    /// white, so it looks the same as macOS would draw it in white on black. Values within
    /// `backgroundTolerance` of the background turn black.
    init(background: Float, foreground: Float) {
        let black = background + Self.backgroundTolerance * (foreground - background)
        gain = 1 / (foreground - black)
        offset = -black * gain
    }
}
