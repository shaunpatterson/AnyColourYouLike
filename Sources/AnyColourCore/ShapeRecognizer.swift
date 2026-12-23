import Foundation

/// Turns a roughly drawn stroke into a line, arrow or simple shape.
public enum ShapeRecognizer {
    public static func recognize(_ stroke: Stroke) -> Item.Content? {
        let points = stroke.boardPoints
        guard points.count > 2, let first = points.first, let last = points.last else { return nil }
        let length = points.pathLength
        guard length > 20 else { return nil }

        if let found = arrow(points) ?? arrow(points.reversed()) {
            var line = connector(from: found.tail, to: found.tip, stroke: stroke)
            line.end.arrow = true
            return .connector(line)
        }
        let chord = first.distance(to: last)
        if chord > 0.9 * length {
            guard points.allSatisfy({ distance(from: $0, toSegment: first, last) < 0.08 * chord }) else { return nil }
            return .connector(connector(from: first, to: last, stroke: stroke))
        }
        var box = Rect(first, first)
        for p in points { box = box.union(Rect(p, p)) }
        // A closed outline ends where it began. A scribble can too, but is far longer than one lap.
        guard box.width > 8, box.height > 8, chord < 0.25 * hypot(box.width, box.height) else { return nil }
        return closed(Outline(points: points, box: box, length: length), stroke: stroke).map(Item.Content.shape)
    }

    private static func connector(from start: Point, to end: Point, stroke: Stroke) -> Connector {
        Connector(
            start: .init(point: start), end: .init(point: end), color: stroke.color,
            lineWidth: stroke.points[0].width)
    }

    /// The tail and tip of a straight shaft followed by a head with a barb on each side.
    private static func arrow(_ points: [Point]) -> (tail: Point, tip: Point)? {
        guard let tail = points.first else { return nil }
        let reach = points.map { tail.distance(to: $0) }
        // The tip is where the path first gets (almost) as far as it ever goes, then stops advancing.
        guard let farthest = reach.max(), farthest > 40, var index = reach.firstIndex(where: { $0 >= 0.92 * farthest })
        else { return nil }
        while index + 1 < points.count, reach[index + 1] >= reach[index] { index += 1 }
        let tip = points[index]
        let size = reach[index]
        let head = points[index...]
        guard head.count > 2, Array(head).pathLength < 1.8 * size,
            points[...index].allSatisfy({ distance(from: $0, toSegment: tail, tip) < 0.08 * size })
        else { return nil }

        let forward = Point(x: (tip.x - tail.x) / size, y: (tip.y - tail.y) / size)
        // Each head point as (distance past the tip, distance to the side of the shaft).
        let offsets = head.map { p in
            let d = p - tip
            return Point(x: d.x * forward.x + d.y * forward.y, y: d.y * forward.x - d.x * forward.y)
        }
        guard offsets.allSatisfy({ hypot($0.x, $0.y) < 0.45 * size && $0.x < 0.1 * size }),
            let left = offsets.max(by: { $0.y < $1.y }), let right = offsets.min(by: { $0.y < $1.y }),
            isBarb(left, size: size), isBarb(Point(x: right.x, y: -right.y), size: size)
        else { return nil }
        return (tail, tip)
    }

    /// A barb leaves the shaft to one side and points back towards the tail.
    private static func isBarb(_ offset: Point, size: Double) -> Bool {
        offset.y > 0.07 * size && offset.x < -0.06 * size && atan2(offset.y, -offset.x) < 70 * .pi / 180
    }
}
