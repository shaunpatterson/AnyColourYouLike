import Foundation

public extension Point {
    func rotated(by angle: Double, around pivot: Self) -> Self {
        let d = self - pivot
        return Self(
            x: pivot.x + d.x * cos(angle) - d.y * sin(angle), y: pivot.y + d.x * sin(angle) + d.y * cos(angle))
    }
}

public extension Point {
    /// Even-odd test against a closed polygon.
    func isInside(_ polygon: [Self]) -> Bool {
        var inside = false
        for (a, b) in zip(polygon, polygon.dropFirst() + polygon.prefix(1)) where (a.y > y) != (b.y > y) {
            if x < a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x) { inside.toggle() }
        }
        return inside
    }
}

public extension Rect {
    /// The upright box around this rectangle turned about its centre.
    func rotated(by angle: Double) -> Self {
        guard angle != 0 else { return self }
        let corners = [Point(x: minX, y: minY), Point(x: maxX, y: minY), Point(x: maxX, y: maxY)]
            .map { point in point.rotated(by: angle, around: center) }
        let halfWidth = corners.map { point in abs(point.x - midX) }.max() ?? 0
        let halfHeight = corners.map { point in abs(point.y - midY) }.max() ?? 0
        return Self(x: midX - halfWidth, y: midY - halfHeight, width: 2 * halfWidth, height: 2 * halfHeight)
    }

    var minX: Double { x }
    var minY: Double { y }
    var maxX: Double { x + width }
    var maxY: Double { y + height }
    var midX: Double { x + width / 2 }
    var midY: Double { y + height / 2 }
    var center: Point { Point(x: midX, y: midY) }

    /// The rectangle spanning two opposite corners, in either order.
    init(_ a: Point, _ b: Point) {
        self.init(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    func contains(_ p: Point) -> Bool { p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY }

    func encloses(_ o: Self) -> Bool { minX <= o.minX && minY <= o.minY && maxX >= o.maxX && maxY >= o.maxY }

    func intersects(_ o: Self) -> Bool { minX <= o.maxX && o.minX <= maxX && minY <= o.maxY && o.minY <= maxY }

    /// Whether there is more than `gap` between the two both across and down.
    internal func isApart(from o: Self, by gap: Double) -> Bool {
        (max(minX, maxX) + gap < min(o.minX, o.maxX) || max(o.minX, o.maxX) + gap < min(minX, maxX))
            && (max(minY, maxY) + gap < min(o.minY, o.maxY) || max(o.minY, o.maxY) + gap < min(minY, maxY))
    }

    func union(_ o: Self) -> Self {
        Self(Point(x: min(minX, o.minX), y: min(minY, o.minY)), Point(x: max(maxX, o.maxX), y: max(maxY, o.maxY)))
    }

    func insetBy(_ d: Double) -> Self { Self(x: x + d, y: y + d, width: width - 2 * d, height: height - 2 * d) }

    func offsetBy(_ d: Point) -> Self { Self(x: x + d.x, y: y + d.y, width: width, height: height) }

    /// Maps a point of `self` to the matching point of `target`.
    func map(_ p: Point, to target: Self) -> Point {
        Point(
            x: target.x + (width == 0 ? 0 : (p.x - x) / width) * target.width,
            y: target.y + (height == 0 ? 0 : (p.y - y) / height) * target.height)
    }
}

public extension Stroke {
    /// Control points in board coordinates.
    var boardPoints: [Point] {
        let t = transform
        return points.map { p in
            Point(x: t.a * p.x + t.c * p.y + t.tx, y: t.b * p.x + t.d * p.y + t.ty)
        }
    }

    var bounds: Rect {
        let t = transform
        var pad = 0.0
        var box: Rect?
        for p in points {
            pad = max(pad, p.width, p.height)
            let place = Point(x: t.a * p.x + t.c * p.y + t.tx, y: t.b * p.x + t.d * p.y + t.ty)
            box = box?.union(Rect(place, place)) ?? Rect(place, place)
        }
        return box?.insetBy(-pad / 2) ?? Rect(x: 0, y: 0, width: 0, height: 0)
    }

    mutating func rotate(by angle: Double, around pivot: Point) {
        let t = transform
        let (cosine, sine) = (cos(angle), sin(angle))
        let origin = Point(x: t.tx, y: t.ty).rotated(by: angle, around: pivot)
        transform = Transform(
            a: t.a * cosine - t.b * sine, b: t.a * sine + t.b * cosine, c: t.c * cosine - t.d * sine,
            d: t.c * sine + t.d * cosine, tx: origin.x, ty: origin.y)
    }

    /// Moves and scales by editing the transform only, so stored points never change.
    mutating func apply(from source: Rect, to target: Rect) {
        let sx = source.width == 0 ? 1 : target.width / source.width
        let sy = source.height == 0 ? 1 : target.height / source.height
        let t = transform
        transform = Transform(
            a: t.a * sx, b: t.b * sy, c: t.c * sx, d: t.d * sy,
            tx: target.x + (t.tx - source.x) * sx, ty: target.y + (t.ty - source.y) * sy)
    }

    /// Whether `p` is within `tolerance` of the drawn line.
    func isHit(at p: Point, tolerance: Double) -> Bool {
        let all = boardPoints
        let reach = tolerance + (points.first?.width ?? 0) / 2
        guard all.count > 1 else { return all.first.map { $0.distance(to: p) <= reach } ?? false }
        return zip(all, all.dropFirst()).contains { distance(from: p, toSegment: $0, $1) <= reach }
    }
}

public func distance(from p: Point, toSegment a: Point, _ b: Point) -> Double {
    let d = b - a
    let lengthSquared = d.x * d.x + d.y * d.y
    guard lengthSquared > 0 else { return p.distance(to: a) }
    let t = max(0, min(1, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / lengthSquared))
    return p.distance(to: Point(x: a.x + t * d.x, y: a.y + t * d.y))
}

public extension Board {
    /// Spoken by VoiceOver for the canvas, and read by the UI tests.
    var summary: String {
        let count = items.count == 1 ? "1 item" : "\(items.count) items"
        let text = items.map(\.text).filter { !$0.isEmpty }
        return text.isEmpty ? count : "\(count): \(text.joined(separator: ", "))"
    }
}

public extension Connector {
    /// The route as a polyline; curves are sampled.
    var polyline: [Point] {
        let a = start.point
        let b = end.point
        switch route {
        case .straight: return [a, b]
        case .elbow:
            let mid = (a.x + b.x) / 2
            return [a, Point(x: mid, y: a.y), Point(x: mid, y: b.y), b]
        case .curved:
            let mid = (a.x + b.x) / 2
            let c1 = Point(x: mid, y: a.y)
            let c2 = Point(x: mid, y: b.y)
            let steps = 24
            return (0...steps).map { i in
                let t = Double(i) / Double(steps)
                let u = 1 - t
                let w = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                return Point(
                    x: w.0 * a.x + w.1 * c1.x + w.2 * c2.x + w.3 * b.x,
                    y: w.0 * a.y + w.1 * c1.y + w.2 * c2.y + w.3 * b.y)
            }
        }
    }
}

public extension Item {
    /// The space the item covers on the board, allowing for rotation.
    var bounds: Rect { frame.rotated(by: rotation) }

    var frame: Rect {
        get {
            switch content {
            case .ink(let strokes):
                return strokes.dropFirst().reduce(strokes.first?.bounds ?? Rect(x: 0, y: 0, width: 0, height: 0)) {
                    $0.union($1.bounds)
                }
            case .shape(let v): return v.frame
            case .sticky(let v): return v.frame
            case .text(let v): return v.frame
            case .picture(let v): return v.frame
            case .table(let v): return v.frame
            case .link(let v): return v.frame
            case .file(let v): return v.frame
            case .board(let v): return v.frame
            case .connector(let v):
                let all = v.polyline
                return all.dropFirst().reduce(Rect(all[0], all[0])) { $0.union(Rect($1, $1)) }
            }
        }
        set {
            let old = frame
            switch content {
            case .ink(var strokes):
                for i in strokes.indices { strokes[i].apply(from: old, to: newValue) }
                content = .ink(strokes)
            case .shape(var v):
                v.frame = newValue
                content = .shape(v)
            case .sticky(var v):
                v.frame = newValue
                content = .sticky(v)
            case .text(var v):
                v.frame = newValue
                content = .text(v)
            case .picture(var v):
                v.frame = newValue
                content = .picture(v)
            case .table(var v):
                v.frame = newValue
                content = .table(v)
            case .link(var v):
                v.frame = newValue
                content = .link(v)
            case .file(var v):
                v.frame = newValue
                content = .file(v)
            case .board(var v):
                v.frame = newValue
                content = .board(v)
            case .connector(var v):
                // A straight line has no extent on one axis: translate on that axis.
                v.start.point = old.mapOrTranslate(v.start.point, to: newValue)
                v.end.point = old.mapOrTranslate(v.end.point, to: newValue)
                content = .connector(v)
            }
        }
    }

    func isHit(at p: Point, tolerance: Double) -> Bool {
        switch content {
        case .ink(let strokes): strokes.contains { $0.isHit(at: p, tolerance: tolerance) }
        case .connector(let c):
            zip(c.polyline, c.polyline.dropFirst()).contains {
                distance(from: p, toSegment: $0, $1) <= tolerance + c.lineWidth / 2
            }
        // Only by its edge, so that what is inside can be picked, and boxes drawn around it.
        case .shape(let v) where v.container == true:
            v.frame.insetBy(-tolerance).contains(p) && !v.frame.insetBy(tolerance).contains(p)
        default: frame.insetBy(-tolerance).contains(p.rotated(by: -rotation, around: frame.center))
        }
    }

    /// Text shown by the item, for search and editing. Tables join their cells.
    var text: String {
        switch content {
        case .shape(let v): v.text
        case .sticky(let v): v.text
        case .text(let v): v.text
        case .table(let v): v.cells.filter { !$0.isEmpty }.joined(separator: "\n")
        case .link(let v): "\(v.title) \(v.url)"
        case .file(let v): v.name
        case .board(let v): v.title
        case .connector(let v): v.label ?? ""
        case .ink, .picture: ""
        }
    }
}

private extension Rect {
    func mapOrTranslate(_ p: Point, to target: Rect) -> Point {
        var mapped = map(p, to: target)
        if width == 0 { mapped.x = p.x + target.x - x }
        if height == 0 { mapped.y = p.y + target.y - y }
        return mapped
    }
}
