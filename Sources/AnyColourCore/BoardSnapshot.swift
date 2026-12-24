import Foundation

/// A board remembered for undo. Stretches of items that are the same as in an earlier snapshot are kept only once,
/// so that hundreds of steps on a board of thousands of items take little memory.
struct BoardSnapshot {
    /// Stretches end at items whose identifier happens to be a multiple of this, so adding or removing an item
    /// moves no other stretch.
    private static let stretch: UInt8 = 64

    /// The board without its items.
    private var rest: Board
    private var stretches: [[Item]] = []

    init(_ board: Board, sharing earlier: Self?) {
        rest = board
        rest.items = []
        let known = Dictionary((earlier?.stretches ?? []).compactMap { s in s.first.map { ($0.id, s) } }) { a, _ in a }
        var start = 0
        for i in board.items.indices
        where board.items[i].id.uuid.15.isMultiple(of: Self.stretch) || i == board.items.count - 1 {
            if let same = known[board.items[start].id], same.count == i + 1 - start,
                same.indices.allSatisfy({ same[$0] == board.items[start + $0] })
            {
                stretches.append(same)
            } else {
                stretches.append(Array(board.items[start...i]))
            }
            start = i + 1
        }
    }

    var board: Board {
        var whole = rest
        whole.items = Array(stretches.joined())
        return whole
    }
}
