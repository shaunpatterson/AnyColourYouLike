import Foundation

extension Editor {
    /// Keeps attached connector ends on the edge of what they point at.
    ///
    /// Lines do not hold on to each other. A file may say that they do, but then each would move after the other,
    /// for ever if they go round in a circle.
    static func reattach(_ board: inout Board, _ find: inout ItemFinder) -> Bool {
        var hasLoosened = false
        let items = board.items
        for i in items.indices {
            guard case .connector(let old) = items[i].content, old.start.item != nil || old.end.item != nil
            else { continue }
            var c = old
            let startFrame = c.start.item.flatMap { find.position(of: $0, in: items) }.flatMap { items[$0].hold }
            let endFrame = c.end.item.flatMap { find.position(of: $0, in: items) }.flatMap { items[$0].hold }
            if c.start.item != nil, startFrame == nil { c.start.item = nil }
            if c.end.item != nil, endFrame == nil { c.end.item = nil }
            // A loose end counts as a box of no size.
            let from = startFrame ?? Rect(c.start.point, c.start.point)
            let to = endFrame ?? Rect(c.end.point, c.end.point)
            if let startFrame { c.start.point = anchor(on: startFrame, facing: to, route: c.route) }
            if let endFrame { c.end.point = anchor(on: endFrame, facing: from, route: c.route) }
            if (c.start.item, c.end.item) != (old.start.item, old.end.item) { hasLoosened = true }
            if c != old { board.items[i].content = .connector(c) }
        }
        return hasLoosened
    }

    private static func anchor(on rect: Rect, facing other: Rect, route: Connector.Route) -> Point {
        // Curved and elbow lines leave and arrive level, so beside each other they join at the sides.
        if route != .straight {
            if other.minX > rect.maxX { return Point(x: rect.maxX, y: rect.midY) }
            if other.maxX < rect.minX { return Point(x: rect.minX, y: rect.midY) }
        }
        let d = other.center - rect.center
        guard d != .zero else { return rect.center }
        let scale = min(
            d.x == 0 ? .infinity : rect.width / 2 / abs(d.x),
            d.y == 0 ? .infinity : rect.height / 2 / abs(d.y))
        return Point(x: rect.midX + d.x * scale, y: rect.midY + d.y * scale)
    }
}

private extension Item {
    /// The box a line can be attached to.
    var hold: Rect? { if case .connector = content { nil } else { bounds } }
}
