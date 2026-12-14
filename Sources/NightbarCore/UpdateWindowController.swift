import AppKit
import SwiftUI

/// The "Check for Updates" window. It checks for a newer release each time it is shown.
@MainActor
final class UpdateWindowController {
    private let model: UpdateModel
    private let oldCopies: OldCopiesModel
    private lazy var window = makeWindow()
    private var hasBeenShown = false

    private init(model: UpdateModel, oldCopies: OldCopiesModel) {
        self.model = model
        self.oldCopies = oldCopies
    }

    /// A window that checks GitHub for updates to the running app, installs them and deletes old copies.
    static func make() -> UpdateWindowController {
        let oldCopies = OldCopiesModel(handler: OldCopiesCleaner(), currentVersion: .current)
        let model = UpdateModel(
            currentVersion: .current,
            isDevelopmentBuild: AppBuild.isDevelopment,
            checker: GitHubUpdateChecker(),
            installer: UpdateInstaller(),
            onInstall: { oldCopies.deleteCopies(upTo: $0.version) }
        )
        return UpdateWindowController(model: model, oldCopies: oldCopies)
    }

    /// Brings the window to the front, looks for old copies and checks for updates, unless an update is being or has
    /// been installed.
    func show() {
        if !hasBeenShown {
            window.center()
            hasBeenShown = true
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        oldCopies.refresh()
        Task { await model.check() }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentViewController: NSHostingController(rootView: UpdateView(model: model, oldCopies: oldCopies)))
        window.title = "Software Update"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        return window
    }
}
