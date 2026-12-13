import AppKit
import SwiftUI

/// Owns the reusable window for editing the menu bar colours.
@MainActor
final class ColoursWindowController {
    private let model: MenuBarColoursModel
    private lazy var window = makeWindow()

    init(overlay: MenuBarOverlay) {
        model = MenuBarColoursModel(overlay: overlay)
    }

    func show() {
        model.reload()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: ColoursView(model: model)))
        window.title = "Menu Bar Colours"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
