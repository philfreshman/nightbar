import AppKit
import QuartzCore

/// The windows that recolour the menu bar of one screen on one Space: a black strip behind the
/// menu bar, a contrast layer over it, and matching rounded corners below it.
///
/// The strip sits just above the wallpaper, below desktop icons and windows, giving the menu bar
/// a solid base without changing the wallpaper. On a light wallpaper macOS lays a grey gradient
/// over the strip, and it may draw black text: it picks the menu bar colours from the wallpaper
/// and ignores windows. The contrast layer remaps the menu bar to the chosen colours
/// (see `MenuBarShading`).
///
/// The corners sit above windows, so the screen area below the menu bar looks like a rounded
/// rectangle even when a window fills it. They stay below menus, so menus are never cut off.
///
/// The windows belong to one Space, the active one or one given when they are made, so they
/// slide in and out with it when the user swipes between Spaces. Windows that join all Spaces
/// only move to the new Space once the swipe ends, so during it the menu bar would show its own
/// colours.
@MainActor
final class ScreenOverlay {
    /// The contrast window and the two views that change when the menu bar colours change.
    private struct ContrastLayer {
        let window: NSWindow
        let view: ColorRemapView
        let bottomEdgeCover: NSView
    }

    /// The window level of the strip: just above the wallpaper.
    ///
    /// macOS keeps a window called "underbelly" one level above the desktop icons. On a light
    /// wallpaper it lays a grey gradient over the menu bar. The strip must stay below it: above
    /// it, the bar would be black under black text, and the contrast layer would turn it all
    /// to the text colour. With the strip below, the contrast layer gets black text on grey,
    /// which it can remap to the chosen colours.
    static let stripLevel = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) + 1)
    private static let cornerLevel = NSWindow.Level.statusBar
    /// Above the menu bar and its icons, below menus.
    static let contrastLevel = NSWindow.Level(NSWindow.Level.statusBar.rawValue + 1)

    /// How a window behaves while its Space is not shown: it slides in with the Space when the
    /// user swipes to it. A transient window would only appear once the swipe ends, and showing
    /// one would move it to the active Space.
    static let inactiveSpaceBehavior: NSWindow.CollectionBehavior = [.stationary, .ignoresCycle]
    /// How a window behaves while its Space is shown: Mission Control hides it, so it never
    /// colours or rounds the Mission Control view. A stationary window would stay on top of it.
    static let activeSpaceBehavior: NSWindow.CollectionBehavior = [.transient, .ignoresCycle]

    let displayID: CGDirectDisplayID?
    private let colourSpace: NSColorSpace
    private let strip: NSWindow
    private let contrast: ContrastLayer?
    private let corners: [NSWindow]

    /// Whether the windows are on the Space their screen shows now.
    var isOnActiveSpace: Bool {
        strip.isOnActiveSpace
    }

    /// The Space the windows are on, or nil when the window server does not tell (see `Spaces`).
    var spaceID: SpaceID? {
        Spaces.spaceIDs(of: strip).first
    }

    /// The windows from bottom to top: the strip first, so the contrast layer never sits over a
    /// menu bar without its strip. That would flash for a frame.
    private var windowsInShowingOrder: [NSWindow] {
        [strip] + [contrast?.window].compactMap { $0 } + corners
    }

    /// Shows the windows on the active Space, or on `space` when given. That Space may be one the
    /// user has not visited yet.
    init(
        screen: NSScreen, cornerRadius: CornerRadius, shading: MenuBarShading, colours: MenuBarColours,
        space: SpaceID? = nil
    ) {
        displayID = screen.displayID
        colourSpace = screen.colorSpace ?? .sRGB
        strip = Self.makeStrip(for: screen)
        contrast = Self.makeContrastLayer(
            for: screen, shading: shading, colours: colours, colourSpace: colourSpace)
        corners = Self.makeCorners(
            for: screen, radius: cornerRadius.points, fillColour: colours.background.sRGBColor.cgColor)
        show(on: space)
    }

    /// Updates menu bar shading and colours without replacing the windows.
    func setAppearance(shading: MenuBarShading, colours: MenuBarColours) {
        let fillColour = colours.background.sRGBColor.cgColor
        for window in corners {
            (window.contentView as? CornerView)?.setFillColour(fillColour)
        }

        guard let contrast else { return }
        let targets = colours.backdropTargets(in: colourSpace)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        contrast.view.matrices = shading.matrices(
            rowCount: contrast.view.matrices.count, targetBackground: targets.background, targetText: targets.text
        )
        contrast.bottomEdgeCover.layer?.backgroundColor = fillColour
        CATransaction.commit()
    }

    /// Makes the windows transient while their Space is shown and stationary while it is not (see
    /// `activeSpaceBehavior`). Call it whenever the active Space changes.
    func updateBehavior() {
        let behavior = isOnActiveSpace ? Self.activeSpaceBehavior : Self.inactiveSpaceBehavior
        for window in windowsInShowingOrder where window.collectionBehavior != behavior {
            window.collectionBehavior = behavior
        }
    }

    /// Hides the windows in the opposite order of showing them.
    func close() {
        for window in windowsInShowingOrder.reversed() {
            window.orderOut(nil)
        }
    }

    /// Puts the windows on their Space before showing them, so they never appear on the active one.
    /// They are shown stationary, so they stay on that Space, and only then get the behaviour of
    /// their Space.
    private func show(on space: SpaceID?) {
        if let space {
            Spaces.move(windowsInShowingOrder, to: space)
        }
        for window in windowsInShowingOrder {
            window.orderFrontRegardless()
        }
        updateBehavior()
    }

    // MARK: - Making the windows

    private static func makeStrip(for screen: NSScreen) -> NSWindow {
        let strip = makeOverlayWindow(frame: screen.menuBarFrame, level: stripLevel)
        // Keep receiving profile changes even when this screen has no contrast window.
        strip.displaysWhenScreenProfileChanges = true
        strip.backgroundColor = .black
        strip.isOpaque = true
        return strip
    }

    /// Left out when the menu bar hides automatically: app windows then reach the top of the
    /// screen, and the remap would change their colours.
    ///
    /// The layer has one row per point of the menu bar's height, each remapped for the grey macOS
    /// draws in that row.
    private static func makeContrastLayer(
        for screen: NSScreen, shading: MenuBarShading, colours: MenuBarColours, colourSpace: NSColorSpace
    ) -> ContrastLayer? {
        guard screen.reservesSpaceForMenuBar else { return nil }

        let window = makeOverlayWindow(frame: screen.menuBarFrame, level: contrastLevel)
        // The backdrop matrices are built for the screen's current profile.
        window.displaysWhenScreenProfileChanges = true
        window.backgroundColor = .clear
        window.isOpaque = false
        let rowCount = max(Int(screen.menuBarFrame.height.rounded()), 1)
        let targets = colours.backdropTargets(in: colourSpace)
        let remapView = ColorRemapView(
            matrices: shading.matrices(
                rowCount: rowCount, targetBackground: targets.background, targetText: targets.text)
        )
        let cover = makeBottomEdgeCover(width: window.frame.width, fillColour: colours.background.sRGBColor.cgColor)
        remapView.addSubview(cover)
        window.contentView = remapView
        return ContrastLayer(window: window, view: remapView, bottomEdgeCover: cover)
    }

    /// A window right below the menu bar draws its dark border into the menu bar's last pixel
    /// row. The remap for a light menu bar would turn that border into a line in the text colour.
    /// This cover sits above the backdrop rows, so it can fill the edge in the background colour.
    private static func makeBottomEdgeCover(width: CGFloat, fillColour: CGColor) -> NSView {
        let cover = NSView(frame: CGRect(x: 0, y: 0, width: width, height: 1))
        cover.autoresizingMask = [.width]
        cover.wantsLayer = true
        cover.layer?.backgroundColor = fillColour
        return cover
    }

    private static func makeCorners(for screen: NSScreen, radius: CGFloat, fillColour: CGColor) -> [NSWindow] {
        guard radius > 0 else { return [] }

        return ScreenCorner.allCases.map { corner in
            let frame = corner.frame(
                screenFrame: screen.frame, menuBarHeight: screen.menuBarFrame.height, radius: radius
            )
            let window = makeOverlayWindow(frame: frame, level: cornerLevel)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.contentView = CornerView(corner: corner, radius: radius, fillColour: fillColour)
            return window
        }
    }

    /// A borderless window that clicks pass through. It stays on the Space where it appears (see
    /// `updateBehavior`). It appears and disappears at once, without the fade
    /// macOS may give new windows.
    private static func makeOverlayWindow(frame: CGRect, level: NSWindow.Level) -> NSWindow {
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.level = level
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = inactiveSpaceBehavior
        return window
    }
}
