import Foundation

/// How the eraser is set.
public struct Eraser: Codable, Equatable, Sendable {
    /// Across, in view points: it covers the same on screen whatever the zoom.
    public enum Width: Double, Codable, CaseIterable, Sendable { case small = 10, medium = 24, large = 56 }

    /// Rubs out only what it touches, rather than whole strokes.
    public var takesParts = false
    /// Leaves all but the highlighter alone.
    public var onlyMarker = false
    /// Counts only for parts.
    public var width = Width.medium

    public init() {
        // Takes whole strokes of any pen.
    }

    /// Settings of another version are no reason to lose the pens kept with them.
    public init(from decoder: any Decoder) {
        let values = try? decoder.container(keyedBy: CodingKeys.self)
        takesParts = (try? values?.decode(Bool.self, forKey: .takesParts)) ?? false
        onlyMarker = (try? values?.decode(Bool.self, forKey: .onlyMarker)) ?? false
        width = (try? values?.decode(Width.self, forKey: .width)) ?? .medium
    }
}

/// One step of the eraser across the board.
public struct EraserMark: Sendable {
    public let from: Point
    public let to: Point
    public let radius: Double

    public init(from: Point, to: Point, radius: Double) {
        (self.from, self.to, self.radius) = (from, to, radius)
    }

    var bounds: Rect { Rect(from, to).insetBy(-radius) }
}

/// What a step of the eraser leaves of a stroke; `nil` for nothing. It takes boolean operations on outlines, which
/// only the canvas has.
public typealias StrokeCutter = @Sendable (Stroke, EraserMark) -> Stroke?

public extension Editor {
    /// Removes whole strokes touching `p`.
    func erase(at p: Point, radius: Double) {
        erase(EraserMark(from: p, to: p, radius: radius), onlyMarker: false, cutter: nil)
    }

    /// Removes the strokes that a step of the eraser touches, or with a `cutter` only what it touches of them.
    func erase(_ mark: EraserMark, onlyMarker: Bool, cutter: StrokeCutter?) {
        var kept: [(position: Int, strokes: [Stroke])] = []
        for i in index.positions(near: mark.bounds) where board.isEditable(board.items[i]) {
            guard case .ink(let strokes) = board.items[i].content else { continue }
            let rest = strokes.compactMap { stroke in
                if onlyMarker, stroke.inkType != PenKind.marker.rawValue { return stroke }
                // What is left of a line within reach is for the cutter to find, which knows its exact outline.
                guard cutter == nil ? stroke.isHit(by: mark) : stroke.isNear(mark) else { return stroke }
                return cutter?(stroke, mark)
            }
            if rest != strokes { kept.append((i, rest)) }
        }
        if kept.isEmpty { return }
        change { board in
            for (i, strokes) in kept.reversed() {
                if strokes.isEmpty { board.items.remove(at: i) } else { board.items[i].content = .ink(strokes) }
            }
        }
        forgetMissing()
    }
}

extension CanvasController {
    /// The radius of the eraser on the board.
    var eraserRadius: Double {
        (eraser.takesParts ? eraser.width.rawValue / 2 : Self.hitSlop) / viewport.zoom
    }

    /// How the eraser is set.
    public var eraser: Eraser {
        get { pens.eraser ?? Eraser() }
        set { pens.eraser = newValue == Eraser() ? nil : newValue }
    }

    func beginErasing(at p: Point) {
        editor.beginTransaction()
        erase(from: p, to: p)
    }

    /// From where it last was, as a quick movement is only seen here and there.
    func erase(from last: Point, to p: Point) {
        let cutter = eraser.takesParts ? strokeCutter : nil
        editor.erase(
            EraserMark(from: last, to: p, radius: eraserRadius), onlyMarker: eraser.onlyMarker, cutter: cutter)
        drag = .erase(last: p)
        if cutter != nil { eraserSpot = Rect(p, p).insetBy(-eraserRadius) }
    }
}

// MARK: What is left of a stroke

public extension Stroke {
    /// Whether what can be seen of the stroke is within reach of `p`.
    func isHit(at p: Point, tolerance: Double) -> Bool {
        isHit(by: EraserMark(from: p, to: p, radius: tolerance))
    }

    /// The same whether or not that part of it was rubbed out before.
    internal func isNear(_ mark: EraserMark) -> Bool { isHit(by: mark) { _, _, _ in true } }

    internal func isHit(by mark: EraserMark) -> Bool {
        if mask == nil { return isNear(mark) }
        return isHit(by: mark) { i, side, reach in
            if points.count == 1 { return isVisible }
            // Something within reach has to be left, and not only somewhere on this side.
            return places(after: i).contains { share, places in
                let p = Point(
                    x: side.0.x + (side.1.x - side.0.x) * share, y: side.0.y + (side.1.y - side.0.y) * share)
                return distance(from: p, toSegment: mark.from, mark.to) <= reach && places.contains(where: isLeft)
            }
        }
    }

    /// `isThere` is asked about each side within reach, from one point to the next.
    private func isHit(by mark: EraserMark, _ isThere: (Int, (Point, Point), _ reach: Double) -> Bool) -> Bool {
        let all = boardPoints
        // How much wider the line is on the board than it was drawn.
        let scale = abs(transform.a * transform.d - transform.b * transform.c).squareRoot()
        return all.indices.dropLast(all.count > 1 ? 1 : 0).contains { i in
            let next = min(i + 1, all.count - 1)
            let side = (all[i], all[next])
            let reach = mark.radius + max(points[i].width, points[next].width) / 2 * scale
            return segmentDistance(side.0, side.1, mark.from, mark.to) <= reach && isThere(i, side, reach)
        }
    }

    /// Whether anything of the stroke is left to see.
    var isVisible: Bool {
        mask == nil || points.indices.contains { places(after: $0).contains { $0.places.contains(where: isLeft) } }
    }

    private func isLeft(_ p: Point) -> Bool { mask?.contains(p) ?? true }

    /// Places from one point of the stroke to the next, in its own coordinates, each with its edges.
    private func places(after i: Int) -> [(share: Double, places: [Point])] {
        let (a, b) = (points[i], points[min(points.count - 1, i + 1)])
        let around = max(a.width, a.height) * 0.45
        // No further apart than the line is wide, or what is left between two of them would be missed.
        let steps = min(max(4, hypot(b.x - a.x, b.y - a.y) / max(around, 0.1)), 200).rounded(.up)
        return stride(from: 0, through: steps, by: 1).map { step in
            let share = step / steps
            let (x, y) = (a.x + (b.x - a.x) * share, a.y + (b.y - a.y) * share)
            return (
                share,
                [
                    Point(x: x, y: y), Point(x: x - around, y: y), Point(x: x + around, y: y),
                    Point(x: x, y: y - around), Point(x: x, y: y + around),
                ]
            )
        }
    }
}

extension Stroke.Mask {
    /// Whether `p`, in the stroke's own coordinates, is in the part that is left.
    func contains(_ p: Point) -> Bool {
        // How often a line from `p` to the right crosses the outline, upwards and downwards.
        var (up, down) = (0, 0)
        var (last, start) = (Point.zero, Point.zero)
        func cross(_ a: Point, _ b: Point) {
            guard (a.y <= p.y) != (b.y <= p.y), p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) else { return }
            if b.y > a.y { down += 1 } else { up += 1 }
        }
        for element in elements {
            let controls = element.controls
            if case .move = element, let first = controls.first {
                // An outline that was left open counts as closed.
                cross(last, start)
                (last, start) = (first, first)
            } else if let end = controls.last {
                let steps = controls.count > 1 ? 8 : 1
                var before = last
                for step in 1...steps {
                    let next = [PathElement].point(at: Double(step) / Double(steps), of: [last] + controls)
                    cross(before, next)
                    before = next
                }
                last = end
            } else {
                cross(last, start)
                last = start
            }
        }
        cross(last, start)
        return evenOdd ? !(up + down).isMultiple(of: 2) : up != down
    }
}

/// How far two straight lines are apart at the least.
private func segmentDistance(_ a: Point, _ b: Point, _ c: Point, _ d: Point) -> Double {
    func side(_ p: Point, _ q: Point, _ r: Point) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
    if side(a, b, c) * side(a, b, d) < 0, side(c, d, a) * side(c, d, b) < 0 { return 0 }
    return min(
        distance(from: a, toSegment: c, d), distance(from: b, toSegment: c, d), distance(from: c, toSegment: a, b),
        distance(from: d, toSegment: a, b))
}
