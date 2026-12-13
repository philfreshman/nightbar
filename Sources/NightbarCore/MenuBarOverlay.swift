import AppKit

/// The grey menu bar macOS draws and the resolved colours Nightbar shows instead.
struct MenuBarAppearance: Equatable {
    let shading: MenuBarShading
    let colours: MenuBarColours
}

/// Recolours the menu bar of every screen, on every Space.
///
/// Each screen gets one `ScreenOverlay` per Space. Desktops get theirs ahead of time (see
/// `Spaces`), so the menu bar is already recoloured while the user swipes to a desktop for the first
/// time. Without SkyLight, a Space gets its overlay the first time it becomes active, as AppKit
/// can only put a window on the active Space. Full-screen apps are left alone.
@MainActor
final class MenuBarOverlay: NSObject {
    private static let enabledKey = "nightbarEnabled"
    private static let cornerRadiusKey = "cornerRadius"

    private let defaults: UserDefaults
    private let systemIsDark: @MainActor () -> Bool
    private var screenOverlays: [ScreenOverlay] = []
    private var screenLayouts: [ScreenLayout] = []
    private var systemAppearanceObservation: NSKeyValueObservation?
    private var appliedAppearance: MenuBarAppearance?

    /// Lets the colours window refresh its active badge and disabled notice.
    var onSettingsStatusChange: (@MainActor () -> Void)?

    /// The menu bar appearance reported by the status item, which can follow the wallpaper.
    var isMenuBarTintDark = true {
        didSet { applyAppearance(appearance) }
    }

    /// With Reduce Transparency, macOS paints the solid menu bar in the system appearance
    /// even when the status item reports a different appearance.
    var isMenuBarDark: Bool { isTransparencyReduced ? systemIsDark() : isMenuBarTintDark }

    /// Whether Reduce Transparency is on, so macOS paints the menu bar in a solid colour.
    var isTransparencyReduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
        didSet { applyAppearance(appearance) }
    }

    /// Whether Nightbar recolours the menu bar. Saved in user defaults; changing it rebuilds the overlays.
    var isEnabled: Bool {
        get { defaults.object(forKey: Self.enabledKey) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Self.enabledKey)
            rebuild()
            onSettingsStatusChange?()
        }
    }

    /// How round the screen corners are. Saved in user defaults; changing it rebuilds the overlays.
    var cornerRadius: CornerRadius {
        get { defaults.string(forKey: Self.cornerRadiusKey).flatMap(CornerRadius.init(rawValue:)) ?? .standard }
        set {
            defaults.set(newValue.rawValue, forKey: Self.cornerRadiusKey)
            rebuild()
        }
    }

    /// The current menu bar's source greys and matching target colours.
    var appearance: MenuBarAppearance {
        let isDark = isMenuBarDark
        let colours = colours(forDark: isDark)
        return MenuBarAppearance(
            shading: .forMenuBar(isDark: isDark, isTransparencyReduced: isTransparencyReduced),
            colours: MenuBarColours(background: colours.background, text: colours.effectiveText)
        )
    }

    init(
        defaults: UserDefaults = .standard,
        systemIsDark: @escaping @MainActor () -> Bool = {
            NSApplication.shared.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        }
    ) {
        self.defaults = defaults
        self.systemIsDark = systemIsDark
        super.init()
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    /// The saved colours for the given menu bar appearance, or the standard colours.
    func colours(forDark isDark: Bool) -> MenuBarColours {
        guard let data = defaults.data(forKey: Self.coloursKey(forDark: isDark)),
            let colours = try? JSONDecoder().decode(MenuBarColours.self, from: data)
        else { return .standard }
        return colours
    }

    /// Saves the colours for the given menu bar appearance and updates the overlays if it is active.
    func setColours(_ colours: MenuBarColours, forDark isDark: Bool) {
        guard let data = try? JSONEncoder().encode(colours) else { return }
        defaults.set(data, forKey: Self.coloursKey(forDark: isDark))
        applyAppearance(appearance)
    }

    private static func coloursKey(forDark isDark: Bool) -> String {
        isDark ? "menuBarColours.dark" : "menuBarColours.light"
    }

    /// Covers the screens' Spaces and starts following changes to screens and Spaces.
    func start() {
        watchSystemAppearance()
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensDidChange),
            name: NSWindow.didChangeScreenProfileNotification, object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(spacesDidChange),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(spacesDidChange), name: .spacesDidChange, object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(accessibilityDisplayOptionsDidChange),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
        Spaces.startObservingChanges()
        screenLayouts = ScreenLayout.current
        rebuild()
    }
}

// MARK: - Overlays

extension MenuBarOverlay {
    /// Drops the overlays of every Space and covers the Spaces again, so they match the current
    /// screens and settings.
    private func rebuild() {
        for overlay in screenOverlays {
            overlay.close()
        }
        screenOverlays = []
        coverSpaces()
    }

    /// Gives the active Space and the other desktops of every screen exactly one overlay, and
    /// gives each overlay the behaviour of its Space.
    private func coverSpaces() {
        guard isEnabled else { return }
        let appearance = appearance
        applyAppearance(appearance)
        let displaySpaces = Spaces.displaySpaces
        for screen in NSScreen.screens {
            coverActiveSpace(of: screen, appearance: appearance)
            if let displaySpaces, let spaces = Spaces.spaces(of: screen, in: displaySpaces) {
                coverOtherDesktops(of: screen, spaces, appearance: appearance)
            }
        }
        for overlay in screenOverlays {
            overlay.updateBehavior()
        }
    }

    private func coverActiveSpace(of screen: NSScreen, appearance: MenuBarAppearance) {
        let overlays = screenOverlays.filter { $0.displayID == screen.displayID && $0.isOnActiveSpace }
        guard overlays.isEmpty else {
            removeOverlays(overlays.dropFirst())
            return
        }
        guard !FullScreenDetection.showsFullScreenWindow(on: screen.displayID) else { return }

        addOverlay(for: screen, appearance: appearance)
    }

    /// Covers the desktops the screen does not show now, so their menu bars are recoloured before
    /// the first swipe. The active Space is left to `coverActiveSpace`, which checks for full screen.
    private func coverOtherDesktops(of screen: NSScreen, _ spaces: DisplaySpaces, appearance: MenuBarAppearance) {
        for space in spaces.desktopIDs where space != spaces.currentSpaceID {
            let overlays = screenOverlays.filter { $0.displayID == screen.displayID && $0.spaceID == space }
            guard overlays.isEmpty else {
                removeOverlays(overlays.dropFirst())
                continue
            }
            addOverlay(for: screen, appearance: appearance, on: space)
        }
    }

    private func addOverlay(for screen: NSScreen, appearance: MenuBarAppearance, on space: SpaceID? = nil) {
        screenOverlays.append(
            ScreenOverlay(
                screen: screen, cornerRadius: cornerRadius, shading: appearance.shading,
                colours: appearance.colours, space: space
            )
        )
    }

    private func applyAppearance(_ appearance: MenuBarAppearance) {
        guard appearance != appliedAppearance else { return }
        appliedAppearance = appearance
        for overlay in screenOverlays {
            overlay.setAppearance(shading: appearance.shading, colours: appearance.colours)
        }
        onSettingsStatusChange?()
    }

    /// When the user removes a Space, macOS moves its windows to another one, which then has
    /// two overlays. Two contrast layers would remap the menu bar twice.
    private func removeOverlays(_ duplicates: ArraySlice<ScreenOverlay>) {
        for duplicate in duplicates {
            duplicate.close()
        }
        screenOverlays.removeAll { overlay in duplicates.contains { $0 === overlay } }
    }
}

// MARK: - Notifications

extension MenuBarOverlay {
    private func watchSystemAppearance() {
        guard systemAppearanceObservation == nil else { return }
        // These are wake-up signals only. The system appearance is read when choosing the shading.
        systemAppearanceObservation = NSApplication.shared.observe(\.effectiveAppearance) { [weak self] _, _ in
            Task { @MainActor in
                guard let self else { return }
                self.applyAppearance(self.appearance)
            }
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(systemAppearanceDidChange),
            name: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil
        )
    }

    @objc private func systemAppearanceDidChange(_: Notification) {
        applyAppearance(appearance)
    }

    /// The user switched, added or removed a Space.
    @objc private func spacesDidChange(_: Notification) {
        coverSpaces()
    }

    /// The user turned Reduce Transparency, or another display option, on or off.
    @objc private func accessibilityDisplayOptionsDidChange(_: Notification) {
        isTransparencyReduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }

    /// macOS posts this for many reasons. Rebuilding drops the overlays of the other Spaces, so
    /// it only happens when a screen, its colour profile, or its menu bar really changed.
    @objc private func screensDidChange(_: Notification) {
        let layouts = ScreenLayout.current
        guard layouts != screenLayouts else {
            applyAppearance(appearance)
            return
        }
        screenLayouts = layouts
        rebuild()
    }
}

/// The screen geometry and colour profile the overlay windows are built for.
private struct ScreenLayout: Equatable {
    let displayID: CGDirectDisplayID?
    let frame: CGRect
    let menuBarFrame: CGRect
    let reservesSpaceForMenuBar: Bool
    let colourProfile: Data?
    let colourSpaceName: String?

    @MainActor
    static var current: [Self] {
        NSScreen.screens.map { screen in
            let colourSpace = screen.colorSpace ?? .sRGB
            return Self(
                displayID: screen.displayID, frame: screen.frame,
                menuBarFrame: screen.menuBarFrame, reservesSpaceForMenuBar: screen.reservesSpaceForMenuBar,
                colourProfile: colourSpace.iccProfileData, colourSpaceName: colourSpace.localizedName
            )
        }
    }
}
