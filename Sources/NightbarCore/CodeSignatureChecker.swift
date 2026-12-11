import Foundation
import Security

/// Reads who signed the running app and checks who signed another one, so the installer can refuse a stranger's app.
protocol CodeSignatureChecking: Sendable {
    /// The Apple developer Team ID in the running app's signature, or nil when it is signed ad hoc or not at all.
    func teamIdentifierOfRunningApp() -> String?

    /// Whether the app at `url` has a valid signature from an Apple-issued certificate of the given team.
    func isApp(at url: URL, signedByTeam teamIdentifier: String) -> Bool
}

/// Checks code signatures with the Security framework.
struct CodeSignatureChecker {}

extension CodeSignatureChecker: CodeSignatureChecking {
    func teamIdentifierOfRunningApp() -> String? {
        var code: SecCode?
        var staticCode: SecStaticCode?
        var information: CFDictionary?
        guard
            SecCodeCopySelf([], &code) == errSecSuccess, let code,
            SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
            SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information)
                == errSecSuccess,
            let information = information as? [String: Any]
        else { return nil }
        return information[kSecCodeInfoTeamIdentifier as String] as? String
    }

    func isApp(at url: URL, signedByTeam teamIdentifier: String) -> Bool {
        var staticCode: SecStaticCode?
        guard
            SecStaticCodeCreateWithPath(url as CFURL, [], &staticCode) == errSecSuccess, let staticCode,
            let requirement = Self.requirement(forTeam: teamIdentifier)
        else { return false }
        return SecStaticCodeCheckValidity(staticCode, Self.validityFlags, requirement) == errSecSuccess
    }

    /// Checks the whole bundle the way `codesign --verify --deep --strict` does: every architecture, nested code and
    /// resource.
    private static let validityFlags = SecCSFlags(
        rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate
    )

    private static func requirement(forTeam teamIdentifier: String) -> SecRequirement? {
        let text = #"anchor apple generic and certificate leaf[subject.OU] = "\#(teamIdentifier)""#
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess else { return nil }
        return requirement
    }
}
