import Foundation

/// Everything about an item except where it is in the stack. Ink strokes are kept apart, one by one.
struct CollaborationItem: Codable, Equatable, Sendable {
    var content: Item.Content
    var locked: Bool
    var group: UUID?
    var rotation: Double
    var meta: ItemMeta

    init(_ item: Item) {
        if case .ink = item.content { content = .ink([]) } else { content = item.content }
        (locked, group, rotation, meta) = (item.locked, item.group, item.rotation, item.meta)
    }
}

/// Tells the strokes of one ink item apart. It does not change when a stroke is moved or restyled.
struct CollaborationStrokeKey: Codable, Hashable, Sendable, Comparable {
    var time: Double
    var seed: UInt32
    /// Separates strokes that are otherwise alike.
    var copy: Int

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.time, lhs.seed, lhs.copy) < (rhs.time, rhs.seed, rhs.copy)
    }

    static func keyed(_ strokes: [Stroke]) -> [(id: Self, value: Stroke)] {
        var copies: [Self: Int] = [:]
        return strokes.map { stroke in
            var key = Self(time: stroke.createdAt, seed: stroke.randomSeed, copy: 0)
            let alike = copies[key, default: 0]
            copies[key] = alike + 1
            key.copy = alike
            return (key, stroke)
        }
    }
}

/// A single value written by whoever changed it last.
struct CollaborationRegister<Value: Codable & Sendable & Equatable>: Codable, Equatable, Sendable {
    var stamp: CollaborationStamp
    var value: Value

    static func join(_ mine: inout Self?, _ theirs: Self?) {
        guard let theirs else { return }
        if let current = mine {
            let isNewer = theirs.stamp > current.stamp
            let isPreferred =
                theirs.stamp == current.stamp && CollaborationStamp.prefers(theirs.value, to: current.value)
            guard isNewer || isPreferred else { return }
        }
        mine = theirs
    }
}

/// The board's own settings.
struct CollaborationFields: Codable, Equatable, Sendable {
    var title: CollaborationRegister<String>?
    var background: CollaborationRegister<RGBA>?
    var showsGrid: CollaborationRegister<Bool>?
    var paper: CollaborationRegister<Paper?>?
    var appearance: CollaborationRegister<BoardAppearance?>?
    var scale: CollaborationRegister<BoardScale?>?

    var stamps: [CollaborationStamp] {
        [title?.stamp, background?.stamp, showsGrid?.stamp, paper?.stamp, appearance?.stamp, scale?.stamp].compactMap(
            \.self)
    }

    mutating func join(_ other: Self) {
        CollaborationRegister.join(&title, other.title)
        CollaborationRegister.join(&background, other.background)
        CollaborationRegister.join(&showsGrid, other.showsGrid)
        CollaborationRegister.join(&paper, other.paper)
        CollaborationRegister.join(&appearance, other.appearance)
        CollaborationRegister.join(&scale, other.scale)
    }
}

/// The replicated form of a board, or a part of one. Joining the same parts in any order, any number of
/// times, gives the same result.
public struct CollaborationState: Codable, Equatable, Sendable {
    var items = CollaborationList<UUID, CollaborationItem>()
    var strokes: [UUID: CollaborationList<CollaborationStrokeKey, Stroke>] = [:]
    var layers = CollaborationList<UUID, Layer>()
    var scenes = CollaborationList<UUID, BoardScene>()
    var fields = CollaborationFields()

    public init() {}

    public var isEmpty: Bool {
        items.isEmpty && strokes.isEmpty && layers.isEmpty && scenes.isEmpty && fields.stamps.isEmpty
    }

    public mutating func join(_ other: Self) {
        items.join(other.items)
        for (id, list) in other.strokes { strokes[id, default: CollaborationList()].join(list) }
        layers.join(other.layers)
        scenes.join(other.scenes)
        fields.join(other.fields)
    }

    /// The newest clock anywhere in it.
    var clock: Int {
        var newest = fields.stamps.map(\.clock).max() ?? 0
        func see(_ stamp: CollaborationStamp, _ moved: CollaborationStamp) {
            newest = max(newest, stamp.clock, moved.clock)
        }
        for cell in items.cells.values { see(cell.stamp, cell.moved) }
        for list in strokes.values { for cell in list.cells.values { see(cell.stamp, cell.moved) } }
        for cell in layers.cells.values { see(cell.stamp, cell.moved) }
        for cell in scenes.cells.values { see(cell.stamp, cell.moved) }
        return newest
    }
}

/// One participant's replica of a shared board.
public struct CollaborationDocument: Sendable {
    /// More changes than anybody makes to a board.
    private static let longestLead = 1 << 24

    public let peer: UUID
    var clock = 0
    public internal(set) var state = CollaborationState()

    public init(peer: UUID = UUID()) {
        self.peer = peer
    }

    /// The replica of whoever shares `board`. Everything in it is written after `clock`.
    public init(sharing board: Board, peer: UUID = UUID(), after clock: Int = 0) {
        (self.peer, self.clock) = (peer, clock)
        _ = record(from: Board(id: board.id, title: board.title), to: board)
        let stamp = CollaborationStamp(clock: clock, peer: peer)
        state.fields = CollaborationFields(
            title: .init(stamp: stamp, value: board.title),
            background: .init(stamp: stamp, value: board.background),
            showsGrid: .init(stamp: stamp, value: board.showsGrid),
            paper: .init(stamp: stamp, value: board.paper),
            appearance: .init(stamp: stamp, value: board.appearance),
            scale: .init(stamp: stamp, value: board.scale))
    }

    /// Whether changes from a stranger can have been written by somebody working on this board. Everybody's next
    /// change has to carry a later clock than any before it, so one written at the end of time would leave no room.
    public func canFollow(_ changes: CollaborationState) -> Bool { changes.clock - clock <= Self.longestLead }

    /// Takes in changes made elsewhere.
    public mutating func merge(_ changes: CollaborationState) {
        clock = max(clock, changes.clock)
        state.join(changes)
    }

    /// Notes a change made here, returning what has to be told to the others; `nil` if nothing does.
    /// `old` is the board as it was when this replica and the screen last agreed.
    public mutating func record(from old: Board, to new: Board) -> CollaborationState? {
        guard old != new else { return nil }
        clock += 1
        let stamp = CollaborationStamp(clock: clock, peer: peer)
        var changes = CollaborationState()
        recordItems(from: old.items, to: new.items, at: stamp, into: &changes)
        changes.layers = state.layers.record(
            from: old.layers.map { ($0.id, $0) }, to: new.layers.map { ($0.id, $0) }, at: stamp)
        changes.scenes = state.scenes.record(
            from: old.scenes.map { ($0.id, $0) }, to: new.scenes.map { ($0.id, $0) }, at: stamp)
        if old.title != new.title { changes.fields.title = .init(stamp: stamp, value: new.title) }
        if old.background != new.background { changes.fields.background = .init(stamp: stamp, value: new.background) }
        if old.showsGrid != new.showsGrid { changes.fields.showsGrid = .init(stamp: stamp, value: new.showsGrid) }
        if old.paper != new.paper { changes.fields.paper = .init(stamp: stamp, value: new.paper) }
        if old.appearance != new.appearance {
            changes.fields.appearance = .init(stamp: stamp, value: new.appearance)
        }
        if old.scale != new.scale { changes.fields.scale = .init(stamp: stamp, value: new.scale) }
        state.fields.join(changes.fields)
        return changes.isEmpty ? nil : changes
    }

    private mutating func recordItems(
        from old: [Item], to new: [Item], at stamp: CollaborationStamp, into changes: inout CollaborationState
    ) {
        let before = Self.ink(old)
        let after = Self.ink(new)
        for id in Set(before.keys).union(after.keys) where before[id] != after[id] {
            var list = state.strokes[id] ?? CollaborationList()
            let written = list.record(
                from: CollaborationStrokeKey.keyed(before[id] ?? []),
                to: CollaborationStrokeKey.keyed(after[id] ?? []), at: stamp)
            state.strokes[id] = list
            if !written.isEmpty { changes.strokes[id] = written }
        }
        // An ink item goes when its last stroke does. The item itself is never deleted, so that strokes
        // somebody else added to it at the same moment survive.
        let remaining = old.filter { before[$0.id] == nil || after[$0.id] != nil }
        changes.items = state.items.record(
            from: remaining.map { ($0.id, CollaborationItem($0)) },
            to: new.map { ($0.id, CollaborationItem($0)) }, at: stamp)
    }

    private static func ink(_ items: [Item]) -> [UUID: [Stroke]] {
        var result: [UUID: [Stroke]] = [:]
        for item in items {
            if case .ink(let strokes) = item.content { result[item.id] = strokes }
        }
        return result
    }

    /// The board all replicas agree on, under this device's identifier for it.
    public func board(keeping local: Board) -> Board {
        let items = state.items.ordered.compactMap { id, value -> Item? in
            var item = Item(
                id: id, content: value.content, locked: value.locked, group: value.group, rotation: value.rotation,
                meta: value.meta)
            if case .ink = value.content {
                let strokes = state.strokes[id]?.ordered.map(\.value) ?? []
                if strokes.isEmpty { return nil }
                // Ink is turned by its strokes. A board file has nowhere to keep any other turn it is said to have.
                (item.content, item.rotation) = (.ink(strokes), 0)
            }
            return item
        }
        let fields = state.fields
        var board = Board(
            id: local.id, title: fields.title?.value ?? local.title, items: items,
            background: fields.background?.value ?? local.background,
            showsGrid: fields.showsGrid?.value ?? local.showsGrid,
            scenes: state.scenes.ordered.map(\.value), layers: state.layers.ordered.map(\.value))
        board.paper = if let paper = fields.paper { paper.value } else { local.paper }
        board.appearance = if let next = fields.appearance { next.value } else { local.appearance }
        board.scale = if let next = fields.scale { next.value } else { local.scale }
        return board
    }
}
