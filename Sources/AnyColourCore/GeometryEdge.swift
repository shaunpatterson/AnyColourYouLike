import Foundation

/// The edge of a geometry tool, on the board.
enum GeometryEdge {
    case line(Point, Point)
    /// Over the baseline of a protractor turned by `turn` radians.
    case halfCircle(centre: Point, radius: Double, turn: Double)

    /// How near a stroke must begin to an edge to follow it, in view points.
    static let reach = 14.0
    /// How far it may stray from the edge meanwhile. Beyond that it was not meant to follow.
    private static let straying = 28.0
    /// Shorter marks, such as a dot beside the edge, are left as they are.
    private static let shortest = 8.0
    /// Writing beside the edge goes up and down, and is this many times as long as the room it takes.
    private static let detour = 1.5
    private static let trembling = 4.0
    /// How far apart points on a curve may be, in radians. PencilKit draws smoothly between them, inside the circle by
    /// a sixth of the square of this: 0.01 mm at 50 mm.
    static let step = Double.pi / 90

    /// Distance along the edge from where it begins, also before and beyond its ends, and distance from it.
    private func measure(_ p: Point) -> (along: Double, away: Double) {
        switch self {
        case .line(let a, let b):
            let (way, d) = (b - a, p - a)
            return ((d.x * way.x + d.y * way.y) / length, (d.y * way.x - d.x * way.y) / length)
        case .halfCircle(let centre, let radius, let turn):
            let d = (p - centre).rotated(by: -turn, around: .zero)
            // Counted from straight up, so that the jump from one side to the other is below the baseline.
            return ((atan2(d.x, -d.y) + .pi / 2) * radius, d.distance(to: .zero) - radius)
        }
    }

    private var length: Double {
        switch self {
        case .line(let a, let b): a.distance(to: b)
        case .halfCircle(_, let radius, _): .pi * radius
        }
    }

    private func point(at along: Double) -> Point {
        switch self {
        case .line(let a, let b):
            let part = along / length
            return Point(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
        case .halfCircle(let centre, let radius, let turn):
            let angle = turn - .pi + along / radius
            return Point(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
        }
    }

    /// How far from the edge a finger is that wants to draw along it.
    func distance(to p: Point) -> Double {
        point(at: min(length, max(0, measure(p).along))).distance(to: p)
    }

    /// How far `points` stray from the edge if they were drawn along it, or `nil` if they were not.
    func strayed(_ points: [Point], zoom: Double) -> Double? {
        guard let first = points.first, distance(to: first) * zoom <= Self.reach else { return nil }
        let places = points.map(measure)
        let along = places.map(\.along)
        let away = places.map(\.away)
        guard let start = along.min(), let end = along.max(), let low = away.min(), let high = away.max()
        else { return nil }
        let (reached, strayed) = (end - start, max(abs(low), abs(high)))
        guard strayed * zoom <= Self.straying, reached * zoom >= Self.shortest, reached >= 2 * (high - low),
            coarse(points, zoom: zoom).pathLength <= Self.detour * reached
        else { return nil }
        return strayed
    }

    /// Without the trembling of a hand that draws slowly, which adds up to a long way.
    private func coarse(_ points: [Point], zoom: Double) -> [Point] {
        points.reduce(into: []) { kept, p in
            if kept.last.map({ $0.distance(to: p) * zoom >= Self.trembling }) != false { kept.append(p) }
        }
    }

    /// The same stroke along the edge, as far as that goes, with its pressure and speed.
    func straightened(_ stroke: Stroke) -> Stroke? {
        let limit = length
        let places = stroke.boardPoints.map { min(limit, max(0, measure($0).along)) }
        var points: [StrokePoint] = []
        var last: (along: Double, point: StrokePoint)?
        for (along, point) in zip(places, stroke.points) {
            // Past the end of the edge there is nowhere to go, and dabs of ink on one spot would show.
            if along == last?.along { continue }
            let count = last.map { gap(from: $0.along, to: along) } ?? 1
            for i in 1...count {
                let part = Double(i) / Double(count)
                let from = last ?? (along, point)
                guard let own = stroke.transform.undone(self.point(at: from.along + (along - from.along) * part))
                else { return nil }
                points.append(from.point.blended(with: point, part, at: own))
            }
            last = (along, point)
        }
        guard points.count > 1 else { return nil }
        var next = stroke
        next.points = points
        return next
    }

    /// How many steps it takes from one place on the edge to another.
    private func gap(from start: Double, to end: Double) -> Int {
        guard case .halfCircle(_, let radius, _) = self else { return 1 }
        return max(1, Int((abs(end - start) / radius / Self.step).rounded(.up)))
    }
}

private extension Stroke.Transform {
    /// The point that is moved to `p`.
    func undone(_ p: Point) -> Point? {
        let size = a * d - b * c
        guard size != 0 else { return nil }
        let (x, y) = (p.x - tx, p.y - ty)
        return Point(x: (d * x - c * y) / size, y: (a * y - b * x) / size)
    }
}

private extension StrokePoint {
    /// Part of the way from this point to another, but at `place`.
    func blended(with next: Self, _ part: Double, at place: Point) -> Self {
        func mix(_ value: KeyPath<Self, Double>) -> Double {
            self[keyPath: value] + (next[keyPath: value] - self[keyPath: value]) * part
        }
        return Self(
            x: place.x, y: place.y, timeOffset: mix(\.timeOffset), width: mix(\.width), height: mix(\.height),
            opacity: mix(\.opacity), force: mix(\.force),
            // An angle that goes round has no middle.
            azimuth: part < 1 ? azimuth : next.azimuth, altitude: mix(\.altitude),
            secondaryScale: mix(\.secondaryScale), threshold: mix(\.threshold))
    }
}
