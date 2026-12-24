import Foundation

/// Keeps track of what sits in which frame. Items say which frame they are in with `ItemMeta.container`; they
/// are free to be anywhere in it.
enum ContainerLayout {
    private static let slack = 1e-6

    private struct Membership: Hashable {
        let group: UUID?
        let container: UUID?

        init(_ item: Item) { (group, container) = (item.group, item.meta.container) }
    }

    // MARK: Whoever made the change

    /// Lets go of what cannot be held, and puts frames behind what they hold.
    ///
    /// Every device does this for itself after a merge, so the result depends on nothing but the board, and doing
    /// it twice changes nothing more.
    static func settle(_ board: inout Board) {
        var members: [Int] = []
        // Every change comes through here, so boards without frames pay for a glance at two fields and no more.
        for i in board.items.indices {
            if board.items[i].container != nil { members.append(i) }
            // Frames are upright, whatever a file says.
            if board.items[i].rotation != 0, board.items[i].isContainer { board.items[i].rotation = 0 }
        }
        guard !members.isEmpty else { return }
        let holders = release(&board, members)
        NoteLayout.follow(&board, members, holders)
        raise(&board)
    }

    /// Returns the frames, and the notes that something may be written on. `members` are the items that say they are in
    /// or on one.
    private static func release(_ board: inout Board, _ members: [Int]) -> [UUID: Item] {
        let wanted = Set(members.filter { board.items[$0].isInk }.compactMap { board.items[$0].container })
        let holders = firstByID(board.items.filter { $0.isContainer || ($0.isNote && wanted.contains($0.id)) })
        func isHeld(_ item: Item) -> Bool {
            guard item.meta.cell == nil, let holder = item.meta.container.flatMap({ holders[$0] }) else { return false }
            // Writing is on its note even where that has become too small for it.
            return holder.isNote ? item.canBeOnNote : item.reaches(holder.frame)
        }
        let loose = members.filter { !isHeld(board.items[$0]) }
        if !loose.isEmpty {
            // As long as some of a group is in the frame, all of it stays.
            let held = Set(
                members.map { board.items[$0] }.filter { $0.group != nil && isHeld($0) }.map(Membership.init))
            for i in loose where board.items[i].group == nil || !held.contains(Membership(board.items[i])) {
                board.items[i].leaveHolder()
            }
        }
        let remaining = firstByID(board.items.filter(\.isContainer)).compactMapValues(\.meta.container)
        let looped = loops(remaining)
        for i in board.items.indices where board.items[i].isContainer && looped.contains(board.items[i].id) {
            board.items[i].meta.container = nil
        }
        return holders
    }

    /// The frames that would hold themselves, directly or through others. All of them, so that it does not matter
    /// where the search begins.
    private static func loops(_ parents: [UUID: UUID]) -> Set<UUID> {
        var done: Set<UUID> = []
        var looped: Set<UUID> = []
        for start in parents.keys {
            var path: [UUID] = []
            var seen: Set<UUID> = []
            var next: UUID? = start
            while let id = next, !done.contains(id), seen.insert(id).inserted {
                path.append(id)
                next = parents[id]
            }
            if let id = next, let entry = path.firstIndex(of: id) { looped.formUnion(path[entry...]) }
            done.formUnion(path)
        }
        return looped
    }

    /// Moves what is behind its frame to just in front of it. Everything else keeps its order.
    private static func raise(_ board: inout Board) {
        var seen: Set<UUID> = []
        let isOrdered = board.items.allSatisfy { item in
            seen.insert(item.id)
            return item.holder.map(seen.contains) ?? true
        }
        guard !isOrdered else { return }
        var result: [Item] = []
        result.reserveCapacity(board.items.count)
        var placed: Set<UUID> = []
        var waiting: [UUID: [Item]] = [:]
        for item in board.items {
            if let holder = item.holder, !placed.contains(holder) {
                waiting[holder, default: []].append(item)
                continue
            }
            var stack = [item]
            while let next = stack.popLast() {
                result.append(next)
                placed.insert(next.id)
                stack += (waiting.removeValue(forKey: next.id) ?? []).reversed()
            }
        }
        board.items = result
    }

    // MARK: Changes made here

    /// Brings along what is in the frames that a change has moved. Resizing a frame moves nothing.
    /// `index` is that of `old`.
    static func carry(_ board: inout Board, since old: Board, _ index: BoardIndex) {
        var now = ItemFinder(index: index)
        var shifts: [UUID: Point] = [:]
        for i in index.containers {
            let was = old.items[i]
            guard let place = now.position(of: was.id, in: board.items) else { continue }
            let (from, to) = (was.frame, board.items[place].frame)
            if from != to, isSameSize(from, to) { shifts[was.id] = Point(x: to.x - from.x, y: to.y - from.y) }
        }
        guard !shifts.isEmpty else { return }
        var before = EarlierItems(old, index)
        let held = Dictionary(
            grouping: board.items.indices.filter { board.items[$0].meta.container != nil }
        ) { board.items[$0].meta.container }
        var queue = Array(shifts.keys)
        while let id = queue.popLast() {
            guard let shift = shifts[id] else { continue }
            for i in held[id] ?? [] {
                let item = board.items[i]
                // Whatever the change moved itself is already where it should be.
                guard before.version(of: item, near: i)?.content == item.content else { continue }
                board.items[i].frame = item.frame.offsetBy(shift)
                guard item.isContainer else { continue }
                shifts[item.id] = shift
                queue.append(item.id)
            }
        }
    }

    /// Puts what a change has added or moved into the frame it now lies in, and takes it out of the one it has left.
    /// A frame that was resized takes in what it now surrounds, and lets go of what it does not.
    ///
    /// `index` is that of either board, or close to it. While it has no frames there is nothing to join: the first
    /// one gathers what it surrounds as it is made.
    static func join(_ board: inout Board, since old: Board, _ index: BoardIndex) {
        NoteLayout.join(&board, since: old, index)
        guard !index.containers.isEmpty else { return }
        var finder = FrameFinder(board)
        var before = EarlierItems(old, index)
        // Resized or moved, or new, with where it was before.
        var changed: [(id: UUID, was: Rect?)] = []
        for i in board.items.indices where board.items[i].isContainer {
            let was = before.version(of: board.items[i], near: i)?.frame
            if was != board.items[i].frame { changed.append((board.items[i].id, was)) }
        }
        let settled = Set(changed.map(\.id))
        let frames = Set(board.items.lazy.filter(\.isContainer).map(\.id))
        for i in board.items.indices {
            let item = board.items[i]
            let was = before.version(of: item, near: i)
            guard was != item, item.meta.cell == nil, board.isEditable(item),
                // On a note, which goes in a frame itself.
                !item.isInk || item.meta.container.map(frames.contains) ?? true,
                // Taken along by its frame.
                !(item.meta.container.map(settled.contains) ?? false),
                was == nil || was?.meta.cell != nil || was?.bounds != item.bounds,
                // The change itself says where it goes.
                was == nil || was?.meta.container == item.meta.container
            else { continue }
            board.items[i].meta.container = finder.home(of: item)
        }
        for frame in changed {
            guard let was = frame.was, let now = board.items.first(where: { $0.id == frame.id })?.frame,
                !isSameSize(was, now)
            else { continue }
            gather(into: frame.id, on: &board)
        }
        settle(&board)
    }

    /// Takes in what the frame surrounds from around it, and lets go of what it no longer does.
    static func gather(into id: UUID, on board: inout Board) {
        guard let frame = board.items.first(where: { $0.id == id }) else { return }
        var finder = FrameFinder(board)
        for i in board.items.indices {
            let item = board.items[i]
            guard item.id != id, item.meta.cell == nil, board.isEditable(item) else { continue }
            if item.meta.container == id {
                board.items[i].meta.container = finder.home(of: item)
            } else if item.meta.container == frame.meta.container, finder.belongs(item, in: frame) {
                board.items[i].meta.container = id
            }
        }
    }

    private static func isSameSize(_ a: Rect, _ b: Rect) -> Bool {
        abs(a.width - b.width) <= slack && abs(a.height - b.height) <= slack
    }

    private static func firstByID(_ items: [Item]) -> [UUID: Item] {
        Dictionary(items.map { ($0.id, $0) }) { first, _ in first }
    }
}

/// The items of a board as they were before a change, most of them in the same places.
struct EarlierItems {
    private let items: [Item]
    private var finder: ItemFinder

    init(_ board: Board, _ index: BoardIndex) {
        (items, finder) = (board.items, ItemFinder(index: index))
    }

    mutating func version(of item: Item, near i: Int) -> Item? {
        if i < items.count, items[i].id == item.id { return items[i] }
        return finder.position(of: item.id, in: items).map { items[$0] }
    }
}

/// Tells which frame an item belongs in from where it lies. Grouped items count as one.
struct FrameFinder {
    /// An item, or a group, as one box.
    private struct Unit {
        var box: Rect
        /// Frames and lines have to be inside altogether; for the rest it is enough that their middle is.
        var isStrict: Bool
        /// Frames in it, and what they hold, which it cannot go into.
        var barred: Set<UUID>
    }

    private let board: Board
    /// The ones on show, back to front.
    private let frames: [Item]
    private var groups: [UUID: Unit] = [:]

    init(_ board: Board) {
        self.init(board, frames: board.items.filter(\.isContainer))
    }

    /// `frames` are all that `board` has.
    init(_ board: Board, frames: [Item]) {
        self.board = board
        self.frames = frames.filter(board.isVisible)
    }

    /// The frontmost frame that `item` lies in.
    mutating func home(of item: Item) -> UUID? {
        guard !frames.isEmpty else { return nil }
        let unit = unit(of: item)
        return frames.last { Self.fits(unit, in: $0, isHome: $0.id == item.meta.container) }?.id
    }

    mutating func belongs(_ item: Item, in frame: Item) -> Bool { Self.fits(unit(of: item), in: frame, isHome: false) }

    private static func fits(_ unit: Unit, in frame: Item, isHome: Bool) -> Bool {
        // Something laid behind or over the whole frame is not meant for it.
        guard !unit.barred.contains(frame.id), frame.frame.contains(unit.box.center),
            !unit.box.encloses(frame.frame)
        else { return false }
        return !unit.isStrict || isHome || frame.frame.encloses(unit.box)
    }

    private mutating func unit(of item: Item) -> Unit {
        guard let group = item.group else { return makeUnit([item]) }
        if let known = groups[group] { return known }
        let made = makeUnit(board.items.filter { $0.group == group })
        groups[group] = made
        return made
    }

    private func makeUnit(_ items: [Item]) -> Unit {
        let held = Set(items.filter(\.isContainer).map(\.id))
        return Unit(
            box: items.dropFirst().reduce(items[0].bounds) { $0.union($1.bounds) },
            isStrict: !held.isEmpty || items.allSatisfy(\.isConnector),
            barred: held.isEmpty ? [] : held.union(board.contents(of: held)))
    }
}
