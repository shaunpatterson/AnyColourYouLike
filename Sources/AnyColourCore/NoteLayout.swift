import Foundation

/// Keeps what is written on sticky notes on them.
///
/// A drawing says which note it is on with `ItemMeta.container`, as other items say which frame they are in, and each
/// of its strokes says where that note was when the stroke was put in its place. That is enough to put it back in its
/// place wherever the note has gone meanwhile, also when one person writes while another moves the note.
enum NoteLayout {
    // MARK: Whoever made the change

    /// Takes writing to where its note is now. The result depends on nothing but the board. `members` are the items
    /// that say they are in or on something, and `holders` what that may be.
    static func follow(_ board: inout Board, _ members: [Int], _ holders: [UUID: Item]) {
        for i in members {
            guard case .ink(let strokes) = board.items[i].content,
                let note = board.items[i].meta.container.flatMap({ holders[$0] }), note.isNote
            else { continue }
            let place = NotePlace(note)
            if strokes.allSatisfy({ $0.onNote == place }) { continue }
            board.items[i].content = .ink(
                strokes.map { stroke in
                    var next = stroke
                    next.follow(to: place)
                    return next
                })
        }
    }

    // MARK: Changes made here

    /// Where drawings are now: those that were at `places` before a change, and those that it has added.
    private static func drawings(
        _ places: [Int], of old: Board, on board: Board, _ now: inout ItemFinder
    ) -> [Int] {
        let kept = places.compactMap { place in
            old.items.indices.contains(place) ? now.position(of: old.items[place].id, in: board.items) : nil
        }
        if board.items.count <= old.items.count { return kept }
        return kept + board.items.indices.filter { now.index.position(of: board.items[$0].id) == nil }
    }

    /// Notes that writing which a change has made or moved is where it should be. What the change has left alone will
    /// follow its note. `index` is that of `old`.
    static func pin(_ board: inout Board, since old: Board, _ index: BoardIndex) {
        var before = EarlierItems(old, index)
        var now = ItemFinder(index: index)
        for i in drawings(index.heldInk, of: old, on: board, &now) where board.items[i].isInk {
            guard let id = board.items[i].meta.container else { continue }
            if let was = before.version(of: board.items[i], near: i),
                was == board.items[i] || (was.meta.container == id && was.content == board.items[i].content)
            {
                continue
            }
            guard let place = now.position(of: id, in: board.items), board.items[place].isNote else { continue }
            board.items[i].pin(to: board.items[place])
        }
    }

    /// Puts writing that a change has added or moved on the note it now lies on, and takes it off the one it has left.
    static func join(_ board: inout Board, since old: Board, _ index: BoardIndex) {
        var before = EarlierItems(old, index)
        var now = ItemFinder(index: index)
        // Made only when there is something to find.
        var (notes, frames): (NoteFinder?, FrameFinder?)
        var joined: Set<UUID> = []
        var hasLeft = false
        for i in board.items.indices where board.items[i].isInk {
            let was = before.version(of: board.items[i], near: i)
            if was == board.items[i] { continue }
            let item = board.items[i]
            guard item.canBeOnNote, item.isPlaced(since: was), board.isEditable(item) else { continue }
            let own = item.meta.container.flatMap { now.position(of: $0, in: board.items) }
                .flatMap { board.items[$0].isNote ? $0 : nil }
            // Made on its note, or taken along by it.
            if let own, was == nil || !stands(board.items[own], own, &before) { continue }
            let standing = notes ?? NoteFinder(board) { stands(board.items[$0], $0, &before) }
            notes = standing
            let next = standing.home(of: item, on: own.map { board.items[$0] })
            if let next, next.id != item.meta.container {
                board.items[i].join(next, on: board)
                joined.insert(item.id)
            } else if next == nil, own != nil {
                board.items[i].leaveHolder()
                var finder = frames ?? FrameFinder(board)
                board.items[i].meta.container = finder.home(of: board.items[i])
                frames = finder
                hasLeft = true
            }
        }
        if !joined.isEmpty { sink(joined, on: &board) }
        if hasLeft || !joined.isEmpty { ContainerLayout.settle(&board) }
    }

    /// Whether a note is where it was. Nothing is dropped on one that has moved as well: they went together.
    private static func stands(_ note: Item, _ place: Int, _ before: inout EarlierItems) -> Bool {
        before.version(of: note, near: place).map(NotePlace.init) == NotePlace(note)
    }

    /// Puts writing as low in the stack as it can go and look the same, but over its note. Then a note that is laid
    /// over this one hides the writing too.
    static func sink(_ ids: Set<UUID>, on board: inout Board) {
        for id in board.items.map(\.id) where ids.contains(id) {
            guard let i = board.items.firstIndex(where: { $0.id == id }),
                let note = board.items[..<i].firstIndex(where: { $0.id == board.items[i].meta.container })
            else { continue }
            let extent = board.items[i].extent
            let below = board.items[note..<i].lastIndex { $0.extent.intersects(extent) } ?? note
            if below + 1 < i { board.items.insert(board.items.remove(at: i), at: below + 1) }
        }
    }
}

extension Item {
    package var isNote: Bool { if case .sticky = content { true } else { false } }
    package var isInk: Bool { if case .ink = content { true } else { false } }

    /// Whether it can be something written on a note. What is grouped goes with its group, and what is in a cell with
    /// its table.
    var canBeOnNote: Bool { isInk && group == nil && meta.cell == nil }

    /// Says that the writing is in its place on the note.
    mutating func pin(to note: Item) { mark(NotePlace(note)) }

    private mutating func mark(_ place: NotePlace?) {
        guard case .ink(var strokes) = content, strokes.contains(where: { $0.onNote != place }) else { return }
        for i in strokes.indices { strokes[i].onNote = place }
        content = .ink(strokes)
    }

    /// Puts it on a note, and on the note's layer, so that hiding that hides both. On a locked layer it could not be
    /// rubbed out any more, so there it keeps its own.
    mutating func join(_ note: Item, on board: Board) {
        (meta.container, group) = (note.id, nil)
        meta.layer = board.layer(forWritingOn: note, otherwise: meta.layer)
        pin(to: note)
    }

    mutating func leaveHolder() {
        meta.container = nil
        mark(nil)
    }

    /// Whether a change has made it, or moved it without adding strokes or rubbing any out, and does not itself say
    /// what it goes in.
    func isPlaced(since was: Item?) -> Bool {
        guard let was else { return true }
        guard was.meta.container == meta.container, case .ink(let mine) = content, case .ink(let old) = was.content
        else { return false }
        return was.meta.cell != nil || (mine.count == old.count && was.bounds != bounds)
    }
}

extension Board {
    /// The layer of the note, unless that is locked.
    func layer(forWritingOn note: Item, otherwise layer: UUID?) -> UUID? {
        layers.contains { $0.id == note.meta.layer && $0.locked } ? layer : note.meta.layer
    }
}

package extension Board {
    /// Where the writing on each note is, back to front.
    var writing: [UUID: [Int]] {
        let held = items.indices.filter { items[$0].canBeOnNote && items[$0].meta.container != nil }
        if held.isEmpty { return [:] }
        let found = Dictionary(grouping: held) { items[$0].meta.container ?? items[$0].id }
        let notes = Set(items.lazy.filter { $0.isNote && found[$0.id] != nil }.map(\.id))
        return found.filter { notes.contains($0.key) }
    }
}
