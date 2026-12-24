import Foundation

/// A line across the board, or across one page of it, on the far side of which things move.
public struct RoomLine: Equatable, Sendable {
    /// Which way things move to make room. To close a gap they move back.
    public enum Way: CaseIterable, Sendable { case down, right }

    /// A point that the line goes through.
    public var place: Point
    public var way: Way
    /// The page whose contents move, when the line is on one. Everything else then stays.
    public var page: UUID?

    var position: Double { way.along(place) }
}

extension RoomLine.Way {
    func along(_ p: Point) -> Double { self == .down ? p.y : p.x }
    func low(_ box: Rect) -> Double { self == .down ? box.minY : box.minX }
    func high(_ box: Rect) -> Double { self == .down ? box.maxY : box.maxX }
    func middle(_ box: Rect) -> Double { along(box.center) }
    func shift(_ distance: Double) -> Point {
        self == .down ? Point(x: 0, y: distance) : Point(x: distance, y: 0)
    }

    /// Whether two boxes would meet if they went far enough this way.
    func isInLine(_ a: Rect, _ b: Rect) -> Bool {
        self == .down ? a.minX < b.maxX && b.minX < a.maxX : a.minY < b.maxY && b.minY < a.maxY
    }
}

/// What Make Room would do: which things lie beyond the line, and how far they can go.
///
/// Whatever belongs together stays whole, and goes by where its middle is.
public struct RoomPlan: Sendable {
    /// Why things went no further.
    public enum Stop: Sendable { case touching, pageEdge }

    /// Closing a gap leaves this much between things.
    static let clearance = 10.0

    public internal(set) var line: RoomLine
    /// The boxes around the things that move, each as one: a group, a frame, a map.
    public private(set) var boxes: [Rect] = []
    /// The boxes around what lies beyond the line but is locked.
    public private(set) var lockedBoxes: [Rect] = []
    /// What is nearest to the line of all that moves.
    public private(set) var nearest: UUID?
    /// Everything that moves, with what is in it and on it.
    private(set) var ids: Set<UUID> = []
    /// Lines attached at one end only whose loose end moves, and whether that is where they start.
    private(set) var looseEnds: [UUID: Bool] = [:]
    /// Places for the line just before each thing that can move, in order.
    private(set) var stops: [Double] = []
    /// How far things can go back, which is less than nothing, and forth.
    private var least = -Double.infinity
    private var most = Double.infinity
    private var goesBackToPageEdge = false

    public var isEmpty: Bool { boxes.isEmpty }

    /// `index` is that of `board`.
    init(_ board: Board, _ index: BoardIndex, _ line: RoomLine) {
        self.line = line
        let units = RoomUnits(board, index, line)
        let moving = choose(units, on: board)
        stops.sort()
        guard !boxes.isEmpty else { return }
        looseEnds = units.looseEnds(beyond: line.position, line.way)
        var movers: [(low: Double, box: Rect)] = []
        var others: [(high: Double, box: Rect)] = []
        for i in board.items.indices where units.counts[i] && !board.items[i].isConnector {
            let box = TidyLayout.room(for: board.items[i], index.bounds[i])
            if moving[i] { movers.append((line.way.low(box), box)) } else { others.append((line.way.high(box), box)) }
        }
        least = -max(0, Self.gap(behind: movers, others, line.way) - Self.clearance)
        if let page = line.page.flatMap(index.position(of:)) { keep(on: index.bounds[page]) }
    }

    /// Takes what is beyond the line, and returns for each place on the board whether what is there moves.
    private mutating func choose(_ units: RoomUnits, on board: Board) -> [Bool] {
        var moving = [Bool](repeating: false, count: board.items.count)
        var first = Double.infinity
        for unit in units.all {
            guard unit.isVisible, let box = unit.box else { continue }
            let low = line.way.low(box)
            if !unit.isLocked { stops.append(low - Self.clearance / 2) }
            guard line.way.middle(box) > line.position else { continue }
            if unit.isLocked {
                lockedBoxes.append(box)
                continue
            }
            boxes.append(box)
            if low < first {
                first = low
                nearest = board.items[unit.places.first { !board.items[$0].isConnector } ?? unit.places[0]].id
            }
            for i in unit.places { moving[i] = true }
            ids.formUnion(unit.places.map { board.items[$0].id })
        }
        return moving
    }

    /// Nothing falls off a page, which cannot grow.
    private mutating func keep(on page: Rect) {
        let way = line.way
        let (top, bottom) = (boxes.map(way.low).min() ?? 0, boxes.map(way.high).max() ?? 0)
        most = max(0, way.high(page) - bottom)
        let back = -max(0, top - way.low(page))
        if back > least { (least, goesBackToPageEdge) = (back, true) }
    }

    /// How far things can go back until the first of them meets something that stays.
    private static func gap(
        behind movers: [(low: Double, box: Rect)], _ others: [(high: Double, box: Rect)], _ way: RoomLine.Way
    ) -> Double {
        // The nearest first, so that most need not be looked at.
        let sorted = others.sorted { $0.high > $1.high }
        var smallest = Double.infinity
        for mover in movers.sorted(by: { $0.low < $1.low }) {
            for other in sorted {
                if mover.low - other.high >= smallest { break }
                guard way.isInLine(mover.box, other.box) else { continue }
                if other.high <= mover.low {
                    smallest = mover.low - other.high
                } else if way.low(other.box) < way.high(mover.box),
                    // What lies on something, such as a locked background, was put there.
                    !other.box.contains(mover.box.center), !mover.box.contains(other.box.center),
                    way.middle(other.box) < way.middle(mover.box)
                {
                    return 0
                }
            }
        }
        return smallest
    }

    /// The nearest to `distance` that things can go, and what stops them if that is not all of it.
    func limited(_ distance: Double) -> (distance: Double, stop: Stop?) {
        if distance > most { return (most, .pageEdge) }
        if distance < least { return (least, goesBackToPageEdge ? .pageEdge : .touching) }
        return (distance, nil)
    }

    /// The plan once things have moved. The line goes back with them, but stays where room was made.
    func moved(by distance: Double) -> Self {
        if distance == 0 { return self }
        var next = self
        let shift = line.way.shift(distance)
        next.boxes = boxes.map { $0.offsetBy(shift) }
        (next.least, next.most) = (least - distance, most - distance)
        if distance < 0 { next.line.place += shift }
        return next
    }
}

extension Editor {
    /// Moves everything in the plan. Attached lines follow.
    func carryOut(_ plan: RoomPlan, by distance: Double) {
        let shift = plan.line.way.shift(distance)
        let places = index.positions(of: plan.ids, in: board.items)
        let ends = plan.looseEnds.compactMap { id, isStart in index.position(of: id).map { ($0, isStart) } }
        change { board in
            for i in places { board.items[i].frame = board.items[i].frame.offsetBy(shift) }
            for (i, isStart) in ends {
                guard case .connector(var line) = board.items[i].content else { continue }
                if isStart { line.start.point += shift } else { line.end.point += shift }
                board.items[i].content = .connector(line)
            }
        }
    }
}
