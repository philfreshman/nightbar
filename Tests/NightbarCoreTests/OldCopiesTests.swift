import Foundation
import Testing

@testable import NightbarCore

struct OldCopiesSelectionTests {
    private let current = AppVersion("1.0.1")!
    private let runningPath = "/Applications/Nightbar.app"

    private func copy(_ path: String, _ version: String?) -> AppCopy {
        AppCopy(url: URL(fileURLWithPath: path), version: version.flatMap(AppVersion.init))
    }

    private func oldCopies(_ copies: [AppCopy]) -> [AppCopy] {
        OldCopiesCleaner.oldCopies(among: copies, running: [runningPath], upTo: current)
    }

    @Test func keepsOlderAndSameVersionCopies() {
        let older = copy("/Users/someone/Downloads/Nightbar.app", "1.0.0")
        let same = copy("/Users/someone/Applications/Nightbar.app", "1.0.1")

        #expect(oldCopies([older, same]) == [older, same])
    }

    @Test func leavesNewerCopiesAlone() {
        #expect(oldCopies([copy("/Users/someone/Applications/Nightbar.app", "1.1.0")]).isEmpty)
    }

    @Test func countsCopiesWithoutVersionAsOld() {
        let unknown = copy("/Users/someone/Downloads/Nightbar.app", nil)

        #expect(oldCopies([unknown]) == [unknown])
    }

    @Test func leavesRunningCopiesAlone() {
        #expect(
            oldCopies([copy(runningPath, "1.0.1"), copy("/Applications/../Applications/Nightbar.app", "1.0.1")]).isEmpty
        )
    }

    @Test(arguments: [
        "/Users/someone/.Trash/Nightbar.app",
        "/private/var/folders/xy/T/AppTranslocation/1234/d/Nightbar.app",
    ])
    func leavesTrashedAndTranslocatedCopiesAlone(path: String) {
        #expect(oldCopies([copy(path, "1.0.0")]).isEmpty)
    }

    @Test func listsEachCopyOnce() {
        let older = copy("/Users/someone/Downloads/Nightbar.app", "1.0.0")

        #expect(oldCopies([older, older]) == [older])
    }
}

@MainActor
struct OldCopiesCleanerTests {
    @Test func deleteRemovesCopiesForGood() throws {
        let folder = try TemporaryFolder()
        let app = folder.url.appendingPathComponent("Nightbar.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)

        try OldCopiesCleaner().delete([AppCopy(url: app, version: nil)])

        #expect(!FileManager.default.fileExists(atPath: app.path))
    }

    @Test func deleteReportsCopiesItCannotDelete() throws {
        let missing = AppCopy(url: URL(fileURLWithPath: "/nonexistent/Nightbar.app"), version: nil)

        #expect(throws: OldCopiesNotDeleted.self) { try OldCopiesCleaner().delete([missing]) }
    }
}

@MainActor
struct OldCopiesModelTests {
    private let current = AppVersion("1.0.1")!
    private let older = AppCopy(url: URL(fileURLWithPath: "/Users/someone/Downloads/Nightbar.app"), version: nil)

    private func makeModel(_ handler: FakeOldCopies, currentVersion: AppVersion? = AppVersion("1.0.1"))
        -> OldCopiesModel
    {
        OldCopiesModel(handler: handler, currentVersion: currentVersion)
    }

    @Test func startsWithNone() {
        #expect(makeModel(FakeOldCopies(copies: [older])).state == .none)
    }

    @Test func refreshLooksUpToRunningVersion() {
        let handler = FakeOldCopies(copies: [older])
        let model = makeModel(handler)

        model.refresh()

        #expect(model.state == .found([older]))
        #expect(handler.askedVersions == [current])
    }

    @Test func refreshFindsNone() {
        let model = makeModel(FakeOldCopies(copies: []))

        model.refresh()

        #expect(model.state == .none)
    }

    @Test func refreshFindsNothingOutsideBundle() {
        let handler = FakeOldCopies(copies: [older])
        let model = makeModel(handler, currentVersion: nil)

        model.refresh()

        #expect(model.state == .none)
        #expect(handler.askedVersions.isEmpty)
    }

    @Test func deletingFoundCopiesEndsDeleted() {
        let handler = FakeOldCopies(copies: [older])
        let model = makeModel(handler)
        model.refresh()

        model.deleteFound()

        #expect(model.state == .deleted([older]))
        #expect(handler.deleted == [[older]])
    }

    @Test func deleteFoundDoesNothingWithoutCopies() {
        let handler = FakeOldCopies(copies: [])
        let model = makeModel(handler)
        model.refresh()

        model.deleteFound()

        #expect(model.state == .none)
        #expect(handler.deleted.isEmpty)
    }

    @Test func deleteCopiesUpToVersionDeletesWithoutLookingFirst() {
        let installed = AppVersion("1.1.0")!
        let handler = FakeOldCopies(copies: [older])
        let model = makeModel(handler)

        model.deleteCopies(upTo: installed)

        #expect(model.state == .deleted([older]))
        #expect(handler.askedVersions == [installed])
        #expect(handler.deleted == [[older]])
    }

    @Test func deleteCopiesUpToVersionLeavesStateWithoutCopies() {
        let handler = FakeOldCopies(copies: [])
        let model = makeModel(handler)

        model.deleteCopies(upTo: current)

        #expect(model.state == .none)
        #expect(handler.deleted.isEmpty)
    }

    @Test func failedDeleteShowsError() {
        let model = makeModel(FakeOldCopies(copies: [older], error: OldCopiesNotDeleted(copies: [older])))
        model.refresh()

        model.deleteFound()

        #expect(model.state == .failed(message: OldCopiesNotDeleted(copies: [older]).localizedDescription))
    }
}

/// Finds the same copies at every version and records what it was asked.
@MainActor
private final class FakeOldCopies: OldCopiesHandling {
    let copies: [AppCopy]
    let error: Error?
    private(set) var askedVersions: [AppVersion] = []
    private(set) var deleted: [[AppCopy]] = []

    init(copies: [AppCopy], error: Error? = nil) {
        self.copies = copies
        self.error = error
    }

    func oldCopies(upTo version: AppVersion) -> [AppCopy] {
        askedVersions.append(version)
        return copies
    }

    func delete(_ copies: [AppCopy]) throws {
        if let error { throw error }
        deleted.append(copies)
    }
}
