import Foundation
import Observation

/// What the update window shows about old copies of Nightbar: none, some that can be deleted, the ones it deleted, or
/// why deleting failed. An installed update deletes old copies without asking.
@MainActor
@Observable
final class OldCopiesModel {
    enum State: Equatable {
        case none
        case found([AppCopy])
        case deleted([AppCopy])
        case failed(message: String)
    }

    private(set) var state: State = .none

    private let handler: OldCopiesHandling
    private let currentVersion: AppVersion?

    /// A nil `currentVersion` (the app runs outside a bundle) finds no copies.
    init(handler: OldCopiesHandling, currentVersion: AppVersion?) {
        self.handler = handler
        self.currentVersion = currentVersion
    }

    /// Looks for copies at the running version or older.
    func refresh() {
        let copies = currentVersion.map(handler.oldCopies(upTo:)) ?? []
        state = copies.isEmpty ? .none : .found(copies)
    }

    /// Deletes the copies the last look found. Does nothing when it found none.
    func deleteFound() {
        guard case .found(let copies) = state else { return }
        delete(copies)
    }

    /// Deletes every copy at `version` or older, as an installed update does for the version it installed.
    func deleteCopies(upTo version: AppVersion) {
        let copies = handler.oldCopies(upTo: version)
        guard !copies.isEmpty else { return }
        delete(copies)
    }

    private func delete(_ copies: [AppCopy]) {
        do {
            try handler.delete(copies)
            state = .deleted(copies)
        } catch {
            state = .failed(message: error.localizedDescription)
        }
    }
}
