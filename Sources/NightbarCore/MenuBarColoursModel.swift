import Observation

/// One of the two independently configurable menu bar appearances.
enum MenuBarColourVariant: CaseIterable {
    case dark, light

    var isDark: Bool { self == .dark }
}

/// Edits the saved menu bar colours and tracks which ones Nightbar is showing.
@MainActor
@Observable
final class MenuBarColoursModel {
    private let overlay: MenuBarOverlay
    private var savedColours: [MenuBarColourVariant: MenuBarColours] = [:]

    private(set) var activeVariant: MenuBarColourVariant = .dark
    private(set) var isEnabled = true

    init(overlay: MenuBarOverlay) {
        self.overlay = overlay
        reload()
        overlay.onSettingsStatusChange = { [weak self] in self?.refreshStatus() }
    }

    /// Reads the current preferences when the window opens.
    func reload() {
        for variant in MenuBarColourVariant.allCases {
            savedColours[variant] = overlay.colours(forDark: variant.isDark)
        }
        refreshStatus()
    }

    func colours(for variant: MenuBarColourVariant) -> MenuBarColours {
        savedColours[variant] ?? .standard
    }

    func setBackground(_ background: RGBColour, for variant: MenuBarColourVariant) {
        save(MenuBarColours(background: background, text: colours(for: variant).text), for: variant)
    }

    /// Changes the explicit text colour only when automatic contrast is off.
    func setText(_ text: RGBColour, for variant: MenuBarColourVariant) {
        let colours = colours(for: variant)
        guard colours.text != nil else { return }
        save(MenuBarColours(background: colours.background, text: text), for: variant)
    }

    /// Starts manual editing with the colour already shown, so switching off automatic contrast does not flash.
    func setAutomaticText(_ isAutomatic: Bool, for variant: MenuBarColourVariant) {
        let colours = colours(for: variant)
        let text = isAutomatic ? nil : colours.effectiveText
        save(MenuBarColours(background: colours.background, text: text), for: variant)
    }

    func reset(_ variant: MenuBarColourVariant) {
        save(.standard, for: variant)
    }

    private func save(_ colours: MenuBarColours, for variant: MenuBarColourVariant) {
        guard colours != self.colours(for: variant) else { return }
        savedColours[variant] = colours
        overlay.setColours(colours, forDark: variant.isDark)
    }

    private func refreshStatus() {
        let variant: MenuBarColourVariant = overlay.isMenuBarDark ? .dark : .light
        if activeVariant != variant { activeVariant = variant }
        if isEnabled != overlay.isEnabled { isEnabled = overlay.isEnabled }
    }
}
