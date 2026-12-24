import Foundation

/// Handwriting and a neater version of it, to be mixed in any proportion.
///
/// Only the places of the points change. Pressure, thickness, colour, timing and grain stay as they were written.
public struct Neatening: Sendable {
    private struct Neater {
        var points: [Point]
        var mask: [PathElement]?
    }

    private let strokes: [Stroke]
    /// By place among `strokes`. Whatever is not writing has none.
    private var neater: [Int: Neater] = [:]

    public init(_ strokes: [Stroke]) {
        self.strokes = strokes
        let upright = WritingMark.upright(strokes)
        let marks = strokes.enumerated().compactMap { WritingMark($1, index: $0, upright: upright) }
        let neatener = Neatener(marks)
        for mark in marks {
            guard let move = neatener.moves[mark.index] else { continue }
            let stroke = strokes[mark.index]
            let placement = upright.after(stroke.transform)
            guard let back = placement.inverse else { continue }
            var points = mark.points.map(move.callAsFunction)
            // What was partly erased has to move with its eraser marks, and those cannot be smoothed.
            if stroke.mask == nil { points = points.smoothed(over: Self.smoothing * neatener.letterHeight) }
            let whole = back.after(move.after(placement))
            neater[mark.index] = Neater(
                points: points.map(back.callAsFunction),
                mask: stroke.mask?.elements.map { $0.mapped(whole.callAsFunction) })
        }
    }

    /// In units of the height of a small letter.
    private static let smoothing = 0.12

    /// Whether no handwriting was found.
    public var isEmpty: Bool { neater.isEmpty }

    /// The strokes in their order, changed by `strength`: 0 leaves them exactly as written, 1 is the neatest.
    public func strokes(at strength: Double) -> [Stroke] {
        guard strength > 0 else { return strokes }
        let share = min(1, strength)
        var result = strokes
        for (index, target) in neater {
            for (i, p) in target.points.enumerated() {
                result[index].points[i].x += (p.x - result[index].points[i].x) * share
                result[index].points[i].y += (p.y - result[index].points[i].y) * share
            }
            guard let mask = target.mask, let old = strokes[index].mask else { continue }
            result[index].mask?.elements = zip(old.elements, mask).map { $0.mixed(with: $1, share) }
        }
        return result
    }
}

extension PathElement {
    /// Part of the way to another element of the same kind.
    func mixed(with other: Self, _ share: Double) -> Self {
        var targets = stride(from: 0, to: other.coordinates.count, by: 2)
            .map { Point(x: other.coordinates[$0], y: other.coordinates[$0 + 1]) }[...]
        return mapped { p in
            guard let target = targets.popFirst() else { return p }
            return Point(x: p.x + (target.x - p.x) * share, y: p.y + (target.y - p.y) * share)
        }
    }
}

private extension [Point] {
    private static let reach = 2.5
    private static let farthest = 0.4

    /// Takes the tremble out of a line. `width` is how much of it is averaged; corners give way only a little,
    /// and the ends stay.
    func smoothed(over width: Double) -> [Point] {
        guard count > 2, width > 0 else { return self }
        var along = [0.0]
        for (a, b) in zip(self, dropFirst()) { along.append(along[along.count - 1] + a.distance(to: b)) }
        let length = along[count - 1]
        var result = self
        var low = 0
        for i in indices.dropFirst().dropLast() {
            while along[i] - along[low] > Self.reach * width { low += 1 }
            var (sum, total) = (Point.zero, 0.0)
            var j = low
            while j < count, along[j] - along[i] <= Self.reach * width {
                let away = (along[j] - along[i]) / width
                // Each point speaks for the stretch of line around it, however densely the pen was sampled.
                let stretch = along[Swift.min(count - 1, j + 1)] - along[Swift.max(0, j - 1)]
                let weight = exp(-away * away / 2) * stretch
                (sum.x, sum.y) = (sum.x + self[j].x * weight, sum.y + self[j].y * weight)
                total += weight
                j += 1
            }
            guard total > 0 else { continue }
            let shift = Point(x: sum.x / total, y: sum.y / total) - self[i]
            let size = hypot(shift.x, shift.y)
            let ends = Swift.min(1, Swift.min(along[i], length - along[i]) / (2 * width))
            let share = ends * (size > Self.farthest * width ? Self.farthest * width / size : 1)
            result[i] = self[i] + Point(x: shift.x * share, y: shift.y * share)
        }
        return result
    }
}
