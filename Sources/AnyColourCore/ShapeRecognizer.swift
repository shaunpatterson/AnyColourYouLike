import Foundation

/// Turns a roughly drawn stroke into a line, rectangle or ellipse.
public enum ShapeRecognizer {
    public static func recognize(_ stroke: Stroke) -> Item.Content? {
        let points = stroke.boardPoints
        guard points.count > 2, let first = points.first, let last = points.last else { return nil }
        let length = zip(points, points.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
        guard length > 20 else { return nil }

        let chord = first.distance(to: last)
        if chord > 0.9 * length {
            guard points.allSatisfy({ distance(from: $0, toSegment: first, last) < 0.08 * chord }) else { return nil }
            return .connector(
                Connector(
                    start: .init(point: first), end: .init(point: last), color: stroke.color,
                    lineWidth: stroke.points[0].width))
        }
        var box = Rect(first, first)
        for p in points { box = box.union(Rect(p, p)) }
        // A rectangle or ellipse is one closed lap: the ends meet, and the path is about one
        // perimeter long. A scribble can end where it began but is far longer than that.
        guard box.width > 8, box.height > 8, chord < 0.25 * hypot(box.width, box.height),
            length < 1.3 * 2 * (box.width + box.height)
        else { return nil }

        // Mean distance of the outline from each ideal, relative to size.
        let size = min(box.width, box.height)
        var rectangle = 0.0
        var ellipse = 0.0
        for p in points {
            rectangle += min(
                abs(p.x - box.minX), abs(p.x - box.maxX), abs(p.y - box.minY), abs(p.y - box.maxY))
            let radial = hypot((p.x - box.midX) / (box.width / 2), (p.y - box.midY) / (box.height / 2))
            ellipse += abs(radial - 1) * size / 2
        }
        let error = min(rectangle, ellipse) / Double(points.count) / size
        guard error < 0.08 else { return nil }
        return .shape(
            Shape(
                kind: rectangle < ellipse ? .rectangle : .ellipse, frame: box, fill: nil, stroke: stroke.color,
                lineWidth: stroke.points[0].width))
    }
}
