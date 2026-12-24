import Foundation

/// When a register was written: a Lamport clock, with the writer breaking ties.
struct CollaborationStamp: Codable, Hashable, Sendable, Comparable {
    var clock: Int
    var peer: UUID

    static func < (lhs: Self, rhs: Self) -> Bool { (lhs.clock, lhs.peer) < (rhs.clock, rhs.peer) }

    /// Which of two values with one stamp everybody keeps. No device writes two, but a damaged or forged message can
    /// say that one did, and then replicas would go on differing for ever.
    static func prefers<Value: Codable & Equatable>(_ new: Value, to old: Value) -> Bool {
        guard new != old else { return false }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let a = try? encoder.encode([new]), let b = try? encoder.encode([old]) else { return false }
        return b.lexicographicallyPrecedes(a)
    }
}

/// One element of a replicated list. Its contents and its place are written independently.
struct CollaborationCell<ID, Value>: Codable, Equatable, Sendable
where ID: Codable & Equatable & Sendable, Value: Codable & Equatable & Sendable {
    var id: ID
    /// Odd while the element exists. Deleting and restoring each add one, so an edit made without
    /// knowing of a deletion can never bring the element back.
    var life: Int
    var stamp: CollaborationStamp
    var value: Value?
    /// Sorts the list back to front; compared digit by digit.
    var position: [UInt32]
    var moved: CollaborationStamp

    var isAlive: Bool { !life.isMultiple(of: 2) }

    /// Keeps the newer write of each register. Commutative, associative and idempotent.
    mutating func join(_ other: Self) {
        let (mine, theirs) = ((life, stamp), (other.life, other.stamp))
        if theirs > mine || (theirs == mine && CollaborationStamp.prefers(other.value, to: value)) {
            (life, stamp, value) = (other.life, other.stamp, other.value)
        }
        if other.moved > moved || (other.moved == moved && position.lexicographicallyPrecedes(other.position)) {
            (moved, position) = (other.moved, other.position)
        }
    }
}

/// A list that replicas can change independently and still agree on once they have seen the same changes.
/// A part of a list is itself a list, so changes are sent as lists holding only the cells written.
struct CollaborationList<ID, Value>: Equatable, Sendable
where ID: Hashable & Comparable & Codable & Sendable, Value: Equatable & Codable & Sendable {
    typealias Cell = CollaborationCell<ID, Value>
    typealias Entry = (id: ID, value: Value)

    private(set) var cells: [ID: Cell] = [:]

    init() {}

    init(_ cells: [Cell]) {
        for cell in cells { join(cell) }
    }

    var isEmpty: Bool { cells.isEmpty }

    /// The elements that exist, back to front.
    var ordered: [Entry] {
        cells.values.filter(\.isAlive)
            .sorted {
                $0.position == $1.position ? $0.id < $1.id : $0.position.lexicographicallyPrecedes($1.position)
            }
            .compactMap { cell in cell.value.map { (cell.id, $0) } }
    }

    mutating func join(_ cell: Cell) {
        if cells[cell.id] == nil { cells[cell.id] = cell } else { cells[cell.id]?.join(cell) }
    }

    mutating func join(_ other: Self) {
        for cell in other.cells.values { join(cell) }
    }

    /// Writes down how this replica's copy changed from `old` to `new`, returning what was written.
    mutating func record(from old: [Entry], to new: [Entry], at stamp: CollaborationStamp) -> Self {
        let before = Dictionary(old.map { ($0.id, $0.value) }) { first, _ in first }
        var written: Set<ID> = []
        for (id, value) in new where before[id] != value {
            if set(value, of: id, restoring: before[id] == nil, at: stamp) { written.insert(id) }
        }
        let after = Set(new.map(\.id))
        for (id, _) in old where !after.contains(id) && cells[id]?.isAlive == true {
            cells[id]?.life += 1
            cells[id]?.value = nil
            cells[id]?.stamp = stamp
            written.insert(id)
        }
        let order = new.map(\.id)
        if order != old.map(\.id) { written.formUnion(place(order, at: stamp)) }
        var delta = Self()
        for id in written { delta.cells[id] = cells[id] }
        return delta
    }

    /// Undoes a deletion, putting the element back where it was.
    mutating func revive(_ id: ID, as value: Value, at stamp: CollaborationStamp) {
        guard cells[id]?.isAlive == false else { return }
        _ = set(value, of: id, restoring: true, at: stamp)
    }

    /// Changes an element that is there.
    mutating func write(_ value: Value, to id: ID, at stamp: CollaborationStamp) {
        if cells[id]?.isAlive == true { _ = set(value, of: id, restoring: false, at: stamp) }
    }

    private mutating func set(_ value: Value, of id: ID, restoring: Bool, at stamp: CollaborationStamp) -> Bool {
        guard var cell = cells[id] else {
            cells[id] = Cell(id: id, life: 1, stamp: stamp, value: value, position: [], moved: stamp)
            return true
        }
        if !cell.isAlive {
            // Only putting an element back on purpose revives it; a change to a stale copy does not.
            guard restoring else { return false }
            cell.life += 1
        }
        (cell.value, cell.stamp) = (value, stamp)
        cells[id] = cell
        return true
    }

    /// Moves as few elements as possible so that positions agree with `order`.
    private mutating func place(_ order: [ID], at stamp: CollaborationStamp) -> [ID] {
        let positions = order.map { cells[$0]?.position ?? [] }
        let kept = CollaborationOrder.increasing(positions.indices.filter { !positions[$0].isEmpty }) {
            positions[$0].lexicographicallyPrecedes(positions[$1])
        }
        var ceilings = [[UInt32]?](repeating: nil, count: order.count)
        var ceiling: [UInt32]?
        for i in order.indices.reversed() {
            ceilings[i] = ceiling
            if kept.contains(i) { ceiling = positions[i] }
        }
        var floor: [UInt32] = []
        var moved: [ID] = []
        for (i, id) in order.enumerated() {
            if kept.contains(i) {
                floor = positions[i]
                continue
            }
            floor = CollaborationOrder.between(floor, ceilings[i])
            cells[id]?.position = floor
            cells[id]?.moved = stamp
            moved.append(id)
        }
        return moved
    }
}

extension CollaborationList: Codable {
    init(from decoder: any Decoder) throws {
        try self.init(decoder.singleValueContainer().decode([Cell].self))
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        // In a fixed order, so that equal lists are stored as equal bytes.
        try container.encode(cells.values.sorted { $0.id < $1.id })
    }
}

enum CollaborationOrder {
    /// Positions this long are never generated by honest replicas.
    static let depthLimit = 64
    private static let step: UInt32 = 1 << 16

    /// A position after `low` and before `high`. Random, so that two replicas rarely choose the same one.
    static func between(_ low: [UInt32], _ high: [UInt32]?) -> [UInt32] {
        var result: [UInt32] = []
        var ceiling = high
        for depth in 0..<depthLimit - 1 {
            let floor = depth < low.count ? low[depth] : 0
            let top = ceiling.map { depth < $0.count ? $0[depth] : 0 } ?? .max
            if top > floor, top - floor > 1 {
                let reach = UInt32.random(in: 1...min(top - floor - 1, step))
                // Stay close to the neighbour that exists, leaving room on the open side.
                result.append(ceiling != nil && depth >= low.count ? top - reach : floor + reach)
                return result
            }
            result.append(floor)
            // Once below `high` on some digit, later digits are free.
            if top > floor { ceiling = nil }
        }
        result.append(.random(in: 1...step))
        return result
    }

    /// The members of a longest run of `items`, not necessarily adjacent, that is strictly increasing.
    static func increasing(_ items: [Int], by precedes: (Int, Int) -> Bool) -> Set<Int> {
        var tails: [Int] = []
        var previous: [Int: Int] = [:]
        for item in items {
            var low = 0
            var high = tails.count
            while low < high {
                let middle = (low + high) / 2
                if precedes(tails[middle], item) { low = middle + 1 } else { high = middle }
            }
            if low > 0 { previous[item] = tails[low - 1] }
            if low == tails.count { tails.append(item) } else { tails[low] = item }
        }
        var result: Set<Int> = []
        var next = tails.last
        while let item = next {
            result.insert(item)
            next = previous[item]
        }
        return result
    }
}
