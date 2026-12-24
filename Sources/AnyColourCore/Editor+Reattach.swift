import Foundation

extension Editor {
    /// Between lines that join the same two items.
    private static let parallelGap = 28.0

    /// Keeps attached connector ends on the edge of what they point at.
    ///
    /// Lines do not hold on to each other. A file may say that they do, but then each would move after the other,
    /// for ever if they go round in a circle.
    static func reattach(_ board: inout Board, _ find: inout ItemFinder) -> Bool {
        var hasLoosened = false
        let items = board.items
        var shared = SharedLines(items)
        for i in items.indices {
            guard case .connector(let old) = items[i].content, old.start.item != nil || old.end.item != nil
            else { continue }
            var c = old
            let start = c.start.item.flatMap { find.position(of: $0, in: items) }.flatMap { items[$0].hold }
            let end = c.end.item.flatMap { find.position(of: $0, in: items) }.flatMap { items[$0].hold }
            if c.start.item != nil, start == nil { c.start.item = nil }
            if c.end.item != nil, end == nil { c.end.item = nil }
            // A loose end counts as a box of no size.
            let from = start?.bounds ?? Rect(c.start.point, c.start.point)
            let to = end?.bounds ?? Rect(c.end.point, c.end.point)
            if let bend = c.bend {
                // It leaves for the top of its curve and not for the other item.
                let top = bend.pull(from: from.center, to: to.center)
                c.start.point = start?.edge(from: from.center, toward: top - from.center) ?? c.start.point
                c.end.point = end?.edge(from: to.center, toward: top - to.center) ?? c.end.point
            } else {
                let aside = shared.shift(for: old, from, to, gap: parallelGap)
                c.start.point = start.map { anchor(on: $0, from, facing: to, route: c.route, aside) } ?? c.start.point
                c.end.point = end.map { anchor(on: $0, to, facing: from, route: c.route, aside) } ?? c.end.point
            }
            if (c.start.item, c.end.item) != (old.start.item, old.end.item) { hasLoosened = true }
            if c != old { board.items[i].content = .connector(c) }
        }
        return hasLoosened
    }

    /// `aside` is how far from the middle the line goes past, so that it is beside others.
    private static func anchor(
        on item: Item, _ box: Rect, facing other: Rect, route: Connector.Route, _ aside: Point
    ) -> Point {
        let start = box.center + aside
        // Curved and elbow lines leave and arrive level, so beside each other they join at the sides.
        if route != .straight, other.minX > box.maxX || other.maxX < box.minX {
            return item.edge(from: start, toward: Point(x: other.minX > box.maxX ? 1 : -1, y: 0))
        }
        let d = other.center - box.center
        return d == .zero ? start : item.edge(from: start, toward: d)
    }
}

/// Lines that join the same two items, which would lie on top of each other.
private struct SharedLines {
    private struct Pair: Hashable {
        let low: UUID
        let high: UUID

        init?(_ line: Connector) {
            guard line.bend == nil, let a = line.start.item, let b = line.end.item, a != b else { return nil }
            (low, high) = a < b ? (a, b) : (b, a)
        }
    }

    private var counts: [Pair: Int] = [:]
    private var used: [Pair: Int] = [:]

    init(_ items: [Item]) {
        for item in items {
            if case .connector(let line) = item.content, let pair = Pair(line) { counts[pair, default: 0] += 1 }
        }
    }

    /// How far to move the next line of its pair out of the way of the others: to both sides in turn.
    mutating func shift(for line: Connector, _ from: Rect, _ to: Rect, gap: Double) -> Point {
        guard let pair = Pair(line), let count = counts[pair], count > 1 else { return .zero }
        let place = used[pair, default: 0]
        used[pair] = place + 1
        // Seen from the same item, whichever way the line goes, or two would trade sides and meet again.
        var d = to.center - from.center
        if line.start.item == pair.high { d = .zero - d }
        let length = (d.x * d.x + d.y * d.y).squareRoot()
        guard length > 0 else { return .zero }
        let room = 0.6 * min(from.width, from.height, to.width, to.height)
        let step = min(gap, room / Double(count - 1)) * (Double(place) - Double(count - 1) / 2)
        return Point(x: -d.y / length * step, y: d.x / length * step)
    }
}

private extension Item {
    /// The item, if a line can be attached to it.
    var hold: Self? { isConnector ? nil : self }
}
