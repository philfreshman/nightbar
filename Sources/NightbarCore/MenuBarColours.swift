import func Foundation.pow

/// An opaque sRGB colour with channels from 0 to 1.
struct RGBColour: Sendable, Equatable {
    let red: Float
    let green: Float
    let blue: Float

    static let black = Self(red: 0, green: 0, blue: 0)
    static let white = Self(red: 1, green: 1, blue: 1)

    /// Clamps each channel to 0...1 and treats NaN as zero.
    init(red: Float, green: Float, blue: Float) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
    }

    /// WCAG relative luminance, calculated from linear rather than encoded sRGB channels.
    fileprivate var relativeLuminance: Double {
        0.2126 * Self.linear(red) + 0.7152 * Self.linear(green) + 0.0722 * Self.linear(blue)
    }

    private static func hasValidChannels(_ channels: Float...) -> Bool {
        channels.allSatisfy { (0...1).contains($0) }
    }

    private static func clamp(_ channel: Float) -> Float {
        channel.isNaN ? 0 : min(max(channel, 0), 1)
    }

    private static func linear(_ channel: Float) -> Double {
        let value = Double(channel)
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
}

extension RGBColour: Codable {
    private enum CodingKeys: String, CodingKey {
        case red, green, blue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let red = try container.decode(Float.self, forKey: .red)
        let green = try container.decode(Float.self, forKey: .green)
        let blue = try container.decode(Float.self, forKey: .blue)
        guard Self.hasValidChannels(red, green, blue) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: container.codingPath, debugDescription: "sRGB channels must be between 0 and 1.")
            )
        }
        self.init(red: red, green: green, blue: blue)
    }
}

/// The background and optional text colour for one menu bar appearance.
struct MenuBarColours: Sendable, Equatable, Codable {
    let background: RGBColour
    /// Nil chooses whichever of white or black has more contrast.
    let text: RGBColour?

    static let standard = Self(background: .black, text: nil)

    /// The chosen text colour, or the one with the higher WCAG contrast ratio. Ties use white.
    var effectiveText: RGBColour {
        if let text { return text }

        let luminance = background.relativeLuminance
        let whiteContrast = 1.05 / (luminance + 0.05)
        let blackContrast = (luminance + 0.05) / 0.05
        return whiteContrast >= blackContrast ? .white : .black
    }
}
