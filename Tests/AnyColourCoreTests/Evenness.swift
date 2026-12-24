import AnyColourCore
import Foundation

/// How evenly a page is written, measured against the letters it was made from.
struct Evenness {
    /// Of one letter: how high it stands, how it leans and how big it is.
    struct Letter {
        var line, word: Int
        /// Where it starts and ends along the line, and the rest of how it was fitted.
        var x, end, drop, lean, height: Double
    }

    let letters: [Letter]

    init(_ page: Writer.Page, as strokes: [Stroke]) {
        letters = page.letters.compactMap { written in
            let pairs = written.points.map { ($0.home, strokes[$0.stroke].boardPoints[$0.point]) }
            return Self.fit(pairs).map { fit in
                Letter(
                    line: written.line, word: written.word, x: fit.x.offset,
                    end: fit.x.offset + fit.x.across * HandLetters.width(written.letter), drop: fit.y.offset,
                    lean: -fit.x.up / fit.y.up, height: -fit.y.up)
            }
        }
    }

    /// Spread of the height letters stand at, about the mean of their own line.
    var baseline: Double { spread(by: \.line, \.drop) }
    var lean: Double { spread(by: { _ in 0 }, \.lean) }
    var height: Double { spread(by: { _ in 0 }, \.height) }

    /// Spread of the gaps between words.
    var gaps: Double {
        let widths = zip(letters, letters.dropFirst()).filter { $0.line == $1.line && $0.word != $1.word }
            .map { $1.x - $0.end }
        let mean = widths.reduce(0, +) / Double(widths.count)
        return (widths.reduce(0) { $0 + pow($1 - mean, 2) } / Double(widths.count)).squareRoot()
    }

    private func spread(by key: (Letter) -> Int, _ value: (Letter) -> Double) -> Double {
        let groups = Dictionary(grouping: letters, by: key).values
        let squares = groups.reduce(0) { sum, group in
            let mean = group.map(value).reduce(0, +) / Double(group.count)
            return sum + group.reduce(0) { $0 + pow(value($1) - mean, 2) }
        }
        return (squares / Double(letters.count)).squareRoot()
    }

    private struct Plane {
        var offset, across, up: Double
    }

    /// The straight mapping nearest to where the points of a letter went.
    private static func fit(_ pairs: [(home: Point, place: Point)]) -> (x: Plane, y: Plane)? {
        let n = Double(pairs.count)
        let home = pairs.reduce(Point.zero) { $0 + $1.home }
        let (mx, my) = (home.x / n, home.y / n)
        var (xx, xy, yy) = (0.0, 0.0, 0.0)
        for p in pairs {
            let (x, y) = (p.home.x - mx, p.home.y - my)
            (xx, xy, yy) = (xx + x * x, xy + x * y, yy + y * y)
        }
        let area = xx * yy - xy * xy
        guard n > 5, area > 1e-6 else { return nil }
        func plane(_ value: (Point) -> Double) -> Plane {
            let mean = pairs.reduce(0) { $0 + value($1.place) } / n
            var (ax, ay) = (0.0, 0.0)
            for p in pairs {
                ax += (p.home.x - mx) * (value(p.place) - mean)
                ay += (p.home.y - my) * (value(p.place) - mean)
            }
            let (across, up) = ((ax * yy - ay * xy) / area, (ay * xx - ax * xy) / area)
            return Plane(offset: mean - across * mx - up * my, across: across, up: up)
        }
        return (plane(\.x), plane(\.y))
    }
}
