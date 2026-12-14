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
        OldCopiesCleaner.oldCopies(among: copies, running: [runningPath], currentVersion: current)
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
struct OldCopiesModelTests {
    private let older = AppCopy(url: URL(fileURLWithPath: "/Users/someone/Downloads/Nightbar.app"), version: nil)

    @Test func startsWithNone() {
        #expect(OldCopiesModel(handler: FakeOldCopies(copies: [older])).state == .none)
    }

    @Test func refreshFindsCopies() {
        let model = OldCopiesModel(handler: FakeOldCopies(copies: [older]))

        model.refresh()

        #expect(model.state == .found([older]))
    }

    @Test func refreshFindsNone() {
        let model = OldCopiesModel(handler: FakeOldCopies(copies: []))

        model.refresh()

        #expect(model.state == .none)
    }

    @Test func movingToTrashEndsRemoved() async {
        let handler = FakeOldCopies(copies: [older])
        let model = OldCopiesModel(handler: handler)
        model.refresh()

        await model.moveToTrash()

        #expect(model.state == .removed)
        #expect(handler.trashed == [[older]])
    }

    @Test func failedMoveShowsError() async {
        let model = OldCopiesModel(handler: FakeOldCopies(copies: [older], error: TrashError()))
        model.refresh()

        await model.moveToTrash()

        #expect(model.state == .failed(message: TrashError.message))
    }

    @Test func moveDoesNothingWithoutCopies() async {
        let handler = FakeOldCopies(copies: [])
        let model = OldCopiesModel(handler: handler)
        model.refresh()

        await model.moveToTrash()

        #expect(model.state == .none)
        #expect(handler.trashed.isEmpty)
    }
}

/// A failure with a fixed message, so a test can look for it in the model's state.
private struct TrashError: LocalizedError {
    static let message = "The Trash could not be reached."
    var errorDescription: String? { Self.message }
}

/// Finds the same copies every time and records what it was asked to trash.
@MainActor
private final class FakeOldCopies: OldCopiesHandling {
    let copies: [AppCopy]
    let error: Error?
    private(set) var trashed: [[AppCopy]] = []

    init(copies: [AppCopy], error: Error? = nil) {
        self.copies = copies
        self.error = error
    }

    func oldCopies() -> [AppCopy] {
        copies
    }

    func moveToTrash(_ copies: [AppCopy]) async throws {
        if let error { throw error }
        trashed.append(copies)
    }
}
