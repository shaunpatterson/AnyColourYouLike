import Foundation

extension Editor {
    /// Keeps items in their table cells and frames, and attached connector ends on the edge of what they point at.
    static func reattach(_ board: inout Board) {
        CellLayout.arrange(&board)
        ContainerLayout.settle(&board)
        var frames: [UUID: Rect]?
        for i in board.items.indices {
            guard case .connector(var c) = board.items[i].content, c.start.item != nil || c.end.item != nil
            else { continue }
            let lookup =
                frames ?? Dictionary(board.items.map { ($0.id, $0.bounds) }) { first, _ in first }
            frames = lookup
            let startFrame = c.start.item.flatMap { lookup[$0] }
            let endFrame = c.end.item.flatMap { lookup[$0] }
            if c.start.item != nil, startFrame == nil { c.start.item = nil }
            if c.end.item != nil, endFrame == nil { c.end.item = nil }
            // A loose end counts as a box of no size.
            let from = startFrame ?? Rect(c.start.point, c.start.point)
            let to = endFrame ?? Rect(c.end.point, c.end.point)
            if let startFrame { c.start.point = anchor(on: startFrame, facing: to, route: c.route) }
            if let endFrame { c.end.point = anchor(on: endFrame, facing: from, route: c.route) }
            board.items[i].content = .connector(c)
        }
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
