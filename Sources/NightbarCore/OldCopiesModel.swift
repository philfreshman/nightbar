import Foundation
import Observation

/// What the update window shows about old copies of Nightbar: none, some that can be moved to the Trash, or how moving
/// them went.
@MainActor
@Observable
final class OldCopiesModel {
    enum State: Equatable {
        case none
        case found([AppCopy])
        case removing([AppCopy])
        case removed
        case failed(message: String)
    }

    private(set) var state: State = .none

    private let handler: OldCopiesHandling

    init(handler: OldCopiesHandling) {
        self.handler = handler
    }

    /// Looks for old copies again, unless some are being moved to the Trash right now.
    func refresh() {
        if case .removing = state { return }
        let copies = handler.oldCopies()
        state = copies.isEmpty ? .none : .found(copies)
    }

    /// Moves the copies the last look found to the Trash. Does nothing when it found none.
    func moveToTrash() async {
        guard case .found(let copies) = state else { return }
        state = .removing(copies)
        do {
            try await handler.moveToTrash(copies)
            state = .removed
        } catch {
            state = .failed(message: error.localizedDescription)
        }
    }
}
