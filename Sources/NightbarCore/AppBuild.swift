import Foundation

/// Tells development builds from releases. `scripts/build-app.sh` makes a development build when it has no Developer
/// ID to sign with, and adds `.dev` to its bundle identifier, so macOS keeps it apart from the installed release.
enum AppBuild {
    private static let developmentIdentifierSuffix = ".dev"

    /// Whether the running app is a development build.
    static var isDevelopment: Bool {
        isDevelopment(bundleIdentifier: Bundle.main.bundleIdentifier)
    }

    /// Whether an app with this bundle identifier is a development build. One without an identifier is not.
    static func isDevelopment(bundleIdentifier: String?) -> Bool {
        bundleIdentifier?.hasSuffix(developmentIdentifierSuffix) ?? false
    }
}
