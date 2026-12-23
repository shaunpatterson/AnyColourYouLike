import Foundation

/// One undo step: the board either side of it, so that undoing can tell its own changes from those
/// other people made meanwhile.
struct EditStep {
    var before: Board
    var after: Board
}

extension Editor {
    /// Takes in a board changed elsewhere. It is not an undo step, and undo leaves those changes alone.
    public func integrate(_ remote: Board) {
        var next = remote
        Self.reattach(&next)
        guard next != board else { return }
        // A drag or text entry in progress must not count the others' changes as its own.
        if let base = transaction {
            transaction = CollaborationPatch(force: true).apply(from: board, to: next, onto: base)
        }
        adopt(next)
        if !next.layers.contains(where: { $0.id == activeLayer }) { activeLayer = nil }
    }

    /// Takes the board from one side of a step to the other, keeping what others changed meanwhile.
    /// Returns `false` if nothing is left of the step to apply.
    func move(from: Board, to: Board) -> Bool {
        var next = to
        if board != from {
            next = CollaborationPatch().apply(from: from, to: to, onto: board)
            Self.reattach(&next)
            guard next != board else { return false }
        }
        adopt(next)
        return true
    }

    private func adopt(_ next: Board) {
        board = next
        selection.formIntersection(next.items.map(\.id))
        revision += 1
    }
}
