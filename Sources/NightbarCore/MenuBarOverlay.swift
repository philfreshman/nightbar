import AppKit

/// Blacks out the menu bar of every screen, on every Space.
///
/// Each screen gets one `ScreenOverlay` per Space. Desktops get theirs ahead of time (see
/// `Spaces`), so the menu bar is already black while the user swipes to a desktop for the first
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

    /// The menu bar appearance reported by the status item, which can follow the wallpaper.
    var isMenuBarTintDark = true {
        didSet { applyShading() }
    }

    /// The solid menu bar follows the system appearance, even when the status item disagrees.
    var isMenuBarDark: Bool { isTransparencyReduced ? systemIsDark() : isMenuBarTintDark }

    /// Whether Reduce Transparency is on, so macOS paints the menu bar in a solid colour.
    var isTransparencyReduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
        didSet { applyShading() }
    }

    /// Whether Nightbar blacks out the menu bar. Saved in user defaults; changing it rebuilds the overlays.
    var isEnabled: Bool {
        get { defaults.object(forKey: Self.enabledKey) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Self.enabledKey)
            rebuild()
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

    var shading: MenuBarShading {
        .forMenuBar(isDark: isMenuBarDark, isTransparencyReduced: isTransparencyReduced)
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

    /// Saves the colours for the given menu bar appearance without updating the overlays.
    func setColours(_ colours: MenuBarColours, forDark isDark: Bool) {
        guard let data = try? JSONEncoder().encode(colours) else { return }
        defaults.set(data, forKey: Self.coloursKey(forDark: isDark))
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

    // MARK: - Overlays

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
        let displaySpaces = Spaces.displaySpaces
        for screen in NSScreen.screens {
            coverActiveSpace(of: screen)
            if let displaySpaces, let spaces = Spaces.spaces(of: screen, in: displaySpaces) {
                coverOtherDesktops(of: screen, spaces)
            }
        }
        for overlay in screenOverlays {
            overlay.updateBehavior()
        }
    }

    private func coverActiveSpace(of screen: NSScreen) {
        let overlays = screenOverlays.filter { $0.displayID == screen.displayID && $0.isOnActiveSpace }
        guard overlays.isEmpty else {
            removeOverlays(overlays.dropFirst())
            return
        }
        guard !FullScreenDetection.showsFullScreenWindow(on: screen.displayID) else { return }

        screenOverlays.append(ScreenOverlay(screen: screen, cornerRadius: cornerRadius, shading: shading))
    }

    /// Covers the desktops the screen does not show now, so they are black before the user first
    /// swipes to them. The active Space is left to `coverActiveSpace`, which checks for full screen.
    private func coverOtherDesktops(of screen: NSScreen, _ spaces: DisplaySpaces) {
        for space in spaces.desktopIDs where space != spaces.currentSpaceID {
            let overlays = screenOverlays.filter { $0.displayID == screen.displayID && $0.spaceID == space }
            guard overlays.isEmpty else {
                removeOverlays(overlays.dropFirst())
                continue
            }
            screenOverlays.append(
                ScreenOverlay(screen: screen, cornerRadius: cornerRadius, shading: shading, space: space))
        }
    }

    private func applyShading() {
        for overlay in screenOverlays {
            overlay.setShading(shading)
        }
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
                self?.applyShading()
            }
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(systemAppearanceDidChange),
            name: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil
        )
    }

    @objc private func systemAppearanceDidChange(_: Notification) {
        applyShading()
    }

    /// The user switched, added or removed a Space.
    @objc private func spacesDidChange(_: Notification) {
        applyShading()
        coverSpaces()
    }

    /// The user turned Reduce Transparency, or another display option, on or off.
    @objc private func accessibilityDisplayOptionsDidChange(_: Notification) {
        isTransparencyReduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }

    /// macOS posts this for many reasons. Rebuilding drops the overlays of the other Spaces, so
    /// it only happens when a screen or its menu bar really changed.
    @objc private func screensDidChange(_: Notification) {
        let layouts = ScreenLayout.current
        guard layouts != screenLayouts else { return }
        screenLayouts = layouts
        rebuild()
    }
}

/// The parts of a screen that decide where its overlay windows go.
private struct ScreenLayout: Equatable {
    let displayID: CGDirectDisplayID?
    let frame: CGRect
    let menuBarFrame: CGRect
    let reservesSpaceForMenuBar: Bool

    @MainActor
    static var current: [Self] {
        NSScreen.screens.map {
            Self(
                displayID: $0.displayID, frame: $0.frame,
                menuBarFrame: $0.menuBarFrame, reservesSpaceForMenuBar: $0.reservesSpaceForMenuBar
            )
        }
    }
}
