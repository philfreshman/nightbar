import Testing

@testable import NightbarCore

struct AppBuildTests {
    @Test func devIdentifierIsDevelopmentBuild() {
        #expect(AppBuild.isDevelopment(bundleIdentifier: "local.nightbar.Nightbar.dev"))
    }

    @Test(arguments: ["local.nightbar.Nightbar", "local.nightbar.Nightbar.devtools", nil] as [String?])
    func otherIdentifiersAreReleases(identifier: String?) {
        #expect(!AppBuild.isDevelopment(bundleIdentifier: identifier))
    }
}
