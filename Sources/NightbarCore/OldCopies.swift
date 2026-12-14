import AppKit

/// A copy of Nightbar somewhere on this Mac.
struct AppCopy: Equatable, Sendable {
    let url: URL
    /// The copy's version, or nil when its Info.plist has none that can be read.
    let version: AppVersion?

    /// Where the copy is, with `~` for the home folder.
    var location: String {
        (url.path as NSString).abbreviatingWithTildeInPath
    }
}

/// Finds old copies of the running app and deletes them, so an update does not leave a second, older Nightbar behind
/// that macOS might open instead.
@MainActor
protocol OldCopiesHandling {
    /// Copies at `version` or older, other than the running copy and copies that are running.
    func oldCopies(upTo version: AppVersion) -> [AppCopy]

    /// Deletes the copies for good, without the Trash. Throws `OldCopiesNotDeleted` for those it could not delete.
    func delete(_ copies: [AppCopy]) throws
}

/// Some old copies could not be deleted, for example because they belong to another user.
struct OldCopiesNotDeleted: LocalizedError {
    let copies: [AppCopy]

    var errorDescription: String? {
        let paths = copies.map(\.location).joined(separator: ", ")
        return "Nightbar could not delete \(paths). Delete \(copies.count == 1 ? "it" : "them") in the Finder."
    }
}

/// Finds copies through LaunchServices, which knows every app bundle macOS has seen, and deletes them with FileManager.
/// A development build finds none: its bundle identifier is its own, and its old copies are build output.
@MainActor
struct OldCopiesCleaner {
    private let appURL: URL
    private let bundleIdentifier: String?

    init(appURL: URL = Bundle.main.bundleURL, bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        self.appURL = appURL
        self.bundleIdentifier = bundleIdentifier
    }

    /// Picks the copies worth deleting, each once: not running, not newer than `version`, and not in a place where
    /// deleting is not ours to do (the Trash, a translocated copy Gatekeeper runs from). A copy without a readable
    /// version counts as old.
    nonisolated static func oldCopies(
        among copies: [AppCopy], running runningPaths: Set<String>, upTo version: AppVersion
    ) -> [AppCopy] {
        var seenPaths = runningPaths
        return copies.filter { copy in
            guard isRemovable(copy.url), seenPaths.insert(path(of: copy.url)).inserted else { return false }
            return copy.version.map { $0 <= version } ?? true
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
    func oldCopies(upTo version: AppVersion) -> [AppCopy] {
        guard let bundleIdentifier, !AppBuild.isDevelopment(bundleIdentifier: bundleIdentifier) else { return [] }
        let copies = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: bundleIdentifier)
            .filter(Self.existsOnWritableVolume)
            .map(Self.copy(at:))
        return Self.oldCopies(among: copies, running: runningPaths(of: bundleIdentifier), upTo: version)
    }

    /// Tries every copy, so one that cannot be deleted does not keep the others.
    func delete(_ copies: [AppCopy]) throws {
        let notDeleted = copies.filter { (try? FileManager.default.removeItem(at: $0.url)) == nil }
        guard notDeleted.isEmpty else { throw OldCopiesNotDeleted(copies: notDeleted) }
    }
}
