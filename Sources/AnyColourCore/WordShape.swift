import Foundation

/// How a word looks when written, whatever its size and place, for telling whether two are the same word.
struct WordShape: Sendable {
    private static let count = 64
    /// How far, in points, one word may run ahead of the other: people do not write at an even pace.
    private static let band = 10
    /// How much the direction of the pen counts next to its place.
    private static let directionWeight: Float = 0.35
    private static let aspectWeight = 0.25
    /// A dash has no height to speak of; this keeps it from being blown up.
    private static let flattest = 0.15

    /// Place in units of the word's height, then direction, in the order it was written.
    private let points: [SIMD4<Float>]
    private let aspect: Double

    init?(_ strokes: [Stroke]) {
        let paths = strokes.map(\.placedPoints).filter { !$0.isEmpty }
        guard let box = Rect(around: paths.joined()) else { return nil }
        let size = max(box.height, box.width * Self.flattest, .leastNonzeroMagnitude)
        aspect = max(box.width, size * Self.flattest) / size
        points = Self.evenly(paths).map { point, direction in
            SIMD4(
                Float((point.x - box.midX) / size), Float((point.y - box.midY) / size), Float(direction.x),
                Float(direction.y))
        }
        guard points.count == Self.count, points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return nil }
    }

    /// 0 for identical writing; grows with the difference.
    func distance(to other: Self) -> Double {
        let n = Self.count
        var last = [Float](repeating: .infinity, count: n + 1)
        last[0] = 0
        for i in 1...n {
            var row = [Float](repeating: .infinity, count: n + 1)
            for j in max(1, i - Self.band)...min(n, i + Self.band) {
                let d = points[i - 1] - other.points[j - 1]
                let place = (d.x * d.x + d.y * d.y).squareRoot()
                let turn = (d.z * d.z + d.w * d.w).squareRoot() * Self.directionWeight
                row[j] = place + turn + min(last[j - 1], last[j], row[j - 1])
            }
            last = row
        }
        return Double(last[n]) / Double(n) + abs(log(aspect / other.aspect)) * Self.aspectWeight
    }

    private struct Piece {
        var from, to: Point
        var length: Double
    }

    /// Points spread evenly along the ink, with the direction of travel. Jumps between strokes do not count.
    private static func evenly(_ paths: [[Point]]) -> [(Point, Point)] {
        var pieces: [Piece] = []
        for path in paths {
            for (a, b) in zip(path, path.dropFirst()) {
                let length = hypot(b.x - a.x, b.y - a.y)
                if length > 0 { pieces.append(Piece(from: a, to: b, length: length)) }
            }
        }
        let total = pieces.reduce(0) { $0 + $1.length }
        guard total > 0, total.isFinite else { return [] }
        var result: [(Point, Point)] = []
        var (index, before) = (0, 0.0)
        for step in 0..<count {
            let wanted = total * Double(step) / Double(count - 1)
            while index < pieces.count - 1, before + pieces[index].length < wanted {
                before += pieces[index].length
                index += 1
            }
            let piece = pieces[index]
            let t = min(1, max(0, (wanted - before) / piece.length))
            let direction = Point(
                x: (piece.to.x - piece.from.x) / piece.length, y: (piece.to.y - piece.from.y) / piece.length)
            result.append(
                (
                    Point(
                        x: piece.from.x + (piece.to.x - piece.from.x) * t,
                        y: piece.from.y + (piece.to.y - piece.from.y) * t), direction
                ))
        }
        return result
    }
}

extension Stroke {
    /// The points where they are on the board.
    var placedPoints: [Point] {
        points.map { p in
            Point(
                x: transform.a * p.x + transform.c * p.y + transform.tx,
                y: transform.b * p.x + transform.d * p.y + transform.ty)
        }
    }
}

extension Rect {
    init?(around points: some Sequence<Point>) {
        var (minX, minY, maxX, maxY) = (Double.infinity, Double.infinity, -Double.infinity, -Double.infinity)
        for p in points {
            (minX, maxX) = (min(minX, p.x), max(maxX, p.x))
            (minY, maxY) = (min(minY, p.y), max(maxY, p.y))
        }
        guard minX <= maxX, minY <= maxY, (maxX - minX + maxY - minY).isFinite else { return nil }
        self.init(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

/// One line of writing: the ink, and what the recogniser made of it, best guess first.
public struct WrittenLine: Sendable {
    public var strokes: [Stroke]
    public var guesses: [String]

    public init(strokes: [Stroke], guesses: [String]) { (self.strokes, self.guesses) = (strokes, guesses) }

    /// The ink of each word, cut at the widest gaps, or `nil` if there are too few gaps for that many words.
    static func split(_ strokes: [Stroke], into count: Int) -> [[Stroke]]? {
        let spans = strokes.enumerated()
            .compactMap { index, stroke in
                Rect(around: stroke.placedPoints).map { (index: index, start: $0.minX, end: $0.maxX) }
            }
            .sorted { $0.start < $1.start }
        guard count > 0, let first = spans.first else { return nil }
        var reach = first.end
        var gaps: [(at: Double, width: Double)] = []
        for span in spans.dropFirst() {
            if span.start > reach { gaps.append((span.start, span.start - reach)) }
            reach = max(reach, span.end)
        }
        guard gaps.count >= count - 1 else { return nil }
        let cuts = gaps.sorted { $0.width > $1.width }.prefix(count - 1).map(\.at).sorted()
        var words = [[(Int, Stroke)]](repeating: [], count: count)
        for span in spans { words[cuts.count { $0 <= span.start }].append((span.index, strokes[span.index])) }
        // Back into the order they were written.
        return words.map { word in word.sorted { $0.0 < $1.0 }.map(\.1) }
    }
}
