import Foundation

/// Keeping up with the board: what follows from a change, where things are, and what has to be drawn again.
extension Editor {
    /// What follows from every change, whoever made it. Add further steps here. The index and the areas to draw
    /// again come from comparing the whole board afterwards, so a step may change any item it likes.
    func followUp(_ board: inout Board) { Self.followUp(&board, from: storedIndex) }

    /// `index` says where items were before the change, which is where most still are. It may be empty.
    static func followUp(_ board: inout Board, from index: BoardIndex) {
        CellLayout.arrange(&board)
        ContainerLayout.settle(&board)
        var find = ItemFinder(index: index)
        // An attached line is in its frame wherever it is, but one that has come loose has to be there itself.
        if reattach(&board, &find) { ContainerLayout.settle(&board) }
    }

    /// Makes `next` the board. Returns `false`, changing nothing, when it is the same as before.
    @discardableResult
    func adopt(_ next: Board) -> Bool {
        var areas = storedIndex.update(from: board.items, to: next.items)
        let sameSettings = board.hasSameSettings(as: next)
        if areas?.isEmpty == true, sameSettings { return false }
        if areas != nil, board.grounds != next.grounds {
            // Lines on a map say something else now, some of them beside it.
            areas? += next.items.indices.filter { next.items[$0].showsLength }.map { storedIndex.extents[$0] }
        }
        replaceBoard(with: next)
        selected = nil
        revision += 1
        damage.note(sameSettings ? areas : nil, revision: revision)
        return true
    }

    /// The boxes around the items that are on show, back to front.
    package var visibleBounds: [Rect] {
        let bounds = index.bounds
        guard board.layers.contains(where: \.hidden) else { return bounds }
        return bounds.indices.filter { board.isVisible(board.items[$0]) }.map { bounds[$0] }
    }

    /// Reading it counts as reading the board, so that views showing something found in it are told of changes.
    package var index: BoardIndex {
        access(keyPath: \.board)
        return storedIndex
    }

    /// The areas of the board changed after `revision`, or `nil` when it all has to be drawn again.
    package func areasChanged(since revision: Int) -> [Rect]? { damage.areas(since: revision, now: self.revision) }

    // MARK: Selection

    var whereSelected: (positions: [Int], frame: Rect?) {
        access(keyPath: \.board)
        let ids = selection
        if let selected { return selected }
        let positions = storedIndex.positions(of: ids, in: board.items)
        let bounds = positions.lazy.map { self.storedIndex.bounds[$0] }
        let found = (positions, bounds.first.map { bounds.dropFirst().reduce($0) { $0.union($1) } })
        selected = found
        return found
    }

    /// Where the selected items are in the board, back to front.
    package var selectedPositions: [Int] { whereSelected.positions }

    /// The boxes around the selected items, back to front.
    package var selectedBounds: [Rect] { whereSelected.positions.map { storedIndex.bounds[$0] } }

    /// Drops from the selection whatever is no longer on the board.
    func forgetMissing() {
        let left = selection.filter { storedIndex.position(of: $0) != nil }
        if left.count != selection.count { selection = left }
    }
}

private extension Item {
    var showsLength: Bool { if case .connector(let line) = content { line.showsLength == true } else { false } }
}

/// The areas recent changes touched, so that a view can draw only those again.
struct DamageLog {
    private static let limit = 64
    private static let areaLimit = 64
    private var entries: [(revision: Int, areas: [Rect]?)] = []

    mutating func note(_ areas: [Rect]?, revision: Int) {
        if entries.count == Self.limit { entries.removeFirst() }
        if let areas, areas.count > Self.areaLimit {
            entries.append((revision, [areas.dropFirst().reduce(areas[0]) { $0.union($1) }]))
        } else {
            entries.append((revision, areas))
        }
    }

    func areas(since revision: Int, now: Int) -> [Rect]? {
        let missed = entries.filter { $0.revision > revision }
        guard missed.count == now - revision else { return nil }
        let known = missed.compactMap(\.areas)
        return known.count == missed.count ? known.flatMap(\.self) : nil
    }
}

/// Finds items by identifier in a board that is being changed, most of which is still where the index has it.
struct ItemFinder {
    let index: BoardIndex
    private var moved: [UUID: Int]?

    init(index: BoardIndex) {
        self.index = index
    }

    mutating func position(of id: UUID, in items: [Item]) -> Int? {
        if let i = index.position(of: id), items.indices.contains(i), items[i].id == id { return i }
        if moved == nil { moved = Dictionary(items.enumerated().map { ($1.id, $0) }) { first, _ in first } }
        return moved?[id]
    }
}
