import AppKit

/// A copy of Nightbar somewhere on this Mac.
struct AppCopy: Equatable, Sendable {
    let url: URL
    /// The copy's version, or nil when its Info.plist has none that can be read.
    let version: AppVersion?
}

/// Finds old copies of the running app and moves them to the Trash, so an update does not leave a second, older
/// Nightbar behind that macOS might open instead.
@MainActor
protocol OldCopiesHandling {
    /// Copies at the running app's version or older, other than the running copy and copies that are running.
    func oldCopies() -> [AppCopy]

    /// Moves the copies to the Trash, where they can still be put back.
    func moveToTrash(_ copies: [AppCopy]) async throws
}

/// Finds copies through LaunchServices, which knows every app bundle macOS has seen, and trashes them with NSWorkspace.
/// A development build finds none: its bundle identifier is its own, and its old copies are build output.
@MainActor
struct OldCopiesCleaner {
    private let appURL: URL
    private let bundleIdentifier: String?
    private let currentVersion: AppVersion?

    init(
        appURL: URL = Bundle.main.bundleURL,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier,
        currentVersion: AppVersion? = .current
    ) {
        self.appURL = appURL
        self.bundleIdentifier = bundleIdentifier
        self.currentVersion = currentVersion
    }

    /// Picks the copies worth removing, each once: not running, not newer than the running app, and not in a place where
    /// removing does nothing or is not ours to do (the Trash, a translocated copy Gatekeeper runs from).
    nonisolated static func oldCopies(
        among copies: [AppCopy], running runningPaths: Set<String>, currentVersion: AppVersion?
    ) -> [AppCopy] {
        var seenPaths = runningPaths
        return copies.filter { copy in
            guard isRemovable(copy.url), seenPaths.insert(path(of: copy.url)).inserted else { return false }
            guard let currentVersion, let version = copy.version else { return true }
            return version <= currentVersion
        }
    }

    /// The path two URLs share when they name the same app, whatever symlinks or `..` led to it.
    nonisolated static func path(of url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }

    private nonisolated static func isRemovable(_ url: URL) -> Bool {
        let path = path(of: url)
        return !path.contains("/.Trash/") && !path.contains("/AppTranslocation/")
    }

    private static func copy(at url: URL) -> AppCopy {
        let version = Bundle(url: url)?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return AppCopy(url: url, version: version.flatMap(AppVersion.init))
    }

    private static func existsOnWritableVolume(_ url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let readOnly = try? url.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly
        return readOnly != true
    }

    private func runningPaths(of bundleIdentifier: String) -> Set<String> {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
        return Set(running.compactMap(\.bundleURL).map(Self.path(of:)) + [Self.path(of: appURL)])
    }
}

extension OldCopiesCleaner: OldCopiesHandling {
    func oldCopies() -> [AppCopy] {
        guard let bundleIdentifier, !AppBuild.isDevelopment(bundleIdentifier: bundleIdentifier) else { return [] }
        let copies = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: bundleIdentifier)
            .filter(Self.existsOnWritableVolume)
            .map(Self.copy(at:))
        return Self.oldCopies(
            among: copies, running: runningPaths(of: bundleIdentifier), currentVersion: currentVersion
        )
    }

    func moveToTrash(_ copies: [AppCopy]) async throws {
        _ = try await NSWorkspace.shared.recycle(copies.map(\.url))
    }
}
