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
        guard board.items.contains(where: { $0.isContainer || $0.meta.container != nil }) else { return }
        straighten(&board)
        release(&board)
        raise(&board)
    }

    /// A frame is an upright rectangle, whatever a file says.
    private static func straighten(_ board: inout Board) {
        for i in board.items.indices {
            guard case .shape(var shape) = board.items[i].content, shape.container == true else { continue }
            (shape.kind, shape.path, shape.flipHorizontal, shape.flipVertical) = (.rectangle, nil, nil, nil)
            if board.items[i].content != .shape(shape) { board.items[i].content = .shape(shape) }
            if board.items[i].rotation != 0 { board.items[i].rotation = 0 }
        }
    }

    private static func release(_ board: inout Board) {
        let frames = firstByID(board.items.filter(\.isContainer))
        func isHeld(_ item: Item) -> Bool {
            guard let frame = item.meta.container.flatMap({ frames[$0] }) else { return false }
            return item.meta.cell == nil && item.reaches(frame.frame)
        }
        let loose = board.items.indices.filter { board.items[$0].meta.container != nil && !isHeld(board.items[$0]) }
        if !loose.isEmpty {
            // As long as some of a group is in the frame, all of it stays.
            let held = Set(board.items.filter { $0.group != nil && isHeld($0) }.map(Membership.init))
            for i in loose where board.items[i].group == nil || !held.contains(Membership(board.items[i])) {
                board.items[i].meta.container = nil
            }
        }
        let remaining = firstByID(board.items.filter(\.isContainer)).compactMapValues(\.meta.container)
        let looped = loops(remaining)
        guard !looped.isEmpty else { return }
        for i in board.items.indices where board.items[i].isContainer && looped.contains(board.items[i].id) {
            board.items[i].meta.container = nil
        }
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
    static func carry(_ board: inout Board, since old: Board) {
        let frames = firstByID(old.items.filter(\.isContainer))
        guard !frames.isEmpty else { return }
        var shifts: [UUID: Point] = [:]
        for item in board.items where item.isContainer {
            guard let was = frames[item.id]?.frame, was != item.frame, isSameSize(was, item.frame) else { continue }
            shifts[item.id] = Point(x: item.frame.x - was.x, y: item.frame.y - was.y)
        }
        guard !shifts.isEmpty else { return }
        let before = firstByID(old.items)
        let held = Dictionary(
            grouping: board.items.indices.filter { board.items[$0].meta.container != nil }
        ) { board.items[$0].meta.container }
        var queue = Array(shifts.keys)
        while let id = queue.popLast() {
            guard let shift = shifts[id] else { continue }
            for i in held[id] ?? [] {
                let item = board.items[i]
                // Whatever the change moved itself is already where it should be.
                guard before[item.id]?.content == item.content else { continue }
                board.items[i].frame = item.frame.offsetBy(shift)
                guard item.isContainer else { continue }
                shifts[item.id] = shift
                queue.append(item.id)
            }
        }
    }

    /// Puts what a change has added or moved into the frame it now lies in, and takes it out of the one it has left.
    /// A frame that was resized takes in what it now surrounds, and lets go of what it does not.
    static func join(_ board: inout Board, since old: Board) {
        guard board.items.contains(where: \.isContainer) else { return }
        let before = firstByID(old.items)
        let changed = board.items.filter { $0.isContainer && before[$0.id]?.frame != $0.frame }
        var finder = FrameFinder(board)
        let settled = Set(changed.map(\.id))
        for i in board.items.indices {
            let item = board.items[i]
            let was = before[item.id]
            guard was != item, item.meta.cell == nil, board.isEditable(item),
                // Taken along by its frame.
                !(item.meta.container.map(settled.contains) ?? false),
                was == nil || was?.meta.cell != nil || was?.bounds != item.bounds
            else { continue }
            board.items[i].meta.container = finder.home(of: item)
        }
        for frame in changed {
            guard let was = before[frame.id]?.frame, !isSameSize(was, frame.frame) else { continue }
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
        self.board = board
        frames = board.items.contains(where: \.isContainer) ? board.visibleItems.filter(\.isContainer) : []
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
