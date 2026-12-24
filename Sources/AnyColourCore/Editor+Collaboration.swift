import Foundation

/// One undo step: the board either side of it, so that undoing can tell its own changes from those
/// other people made meanwhile.
struct EditStep {
    var before: BoardSnapshot
    var after: BoardSnapshot
}

extension Editor {
    /// Takes in a board changed elsewhere. It is not an undo step, and undo leaves those changes alone.
    public func integrate(_ remote: Board) {
        var next = remote
        followUp(&next)
        let before = board
        guard adopt(next) else { return }
        // A drag or text entry in progress must not count the others' changes as its own.
        if let base = transaction {
            var start = CollaborationPatch(force: true).apply(from: before, to: next, onto: base)
            // What others wrote on a note being dragged belongs where the note was, if this is undone.
            followUp(&start)
            transaction = start
        }
        forgetMissing()
        if !next.layers.contains(where: { $0.id == activeLayer }) { activeLayer = nil }
    }

    /// Takes the board from one side of a step to the other, keeping what others changed meanwhile.
    /// Returns `false` if nothing is left of the step to apply.
    func move(from: Board, to: Board) -> Bool {
        let next = taking(from, to: to)
        guard next != board else { return false }
        adopt(next)
        forgetMissing()
        return true
    }

    /// The board taken from one side of a step to the other, with what others changed meanwhile.
    func taking(_ from: Board, to: Board) -> Board {
        if board == from { return to }
        var next = CollaborationPatch().apply(from: from, to: to, onto: board)
        followUp(&next)
        return next
    }
}
