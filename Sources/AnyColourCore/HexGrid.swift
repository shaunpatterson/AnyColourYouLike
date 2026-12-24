import Foundation

/// Six-sided cells standing on a corner, as on the maps of board games. One has its middle at the origin.
public struct HexGrid: Sendable {
    /// Between the middles of two cells side by side. Wide enough for a token.
    let width: Double
    var height: Double { side * 2 }
    private var side: Double { width / 3.0.squareRoot() }
    private var rowHeight: Double { side * 1.5 }

    /// `spacing` is that of the board's other patterns.
    public init(spacing: Double) { width = spacing * 3 }

    private func center(row: Double, column: Double) -> Point {
        Point(x: (column + Self.shift(ofRow: row)) * width, y: row * rowHeight)
    }

    /// Every other row is half a cell to the right.
    private static func shift(ofRow row: Double) -> Double { row.truncatingRemainder(dividingBy: 2) == 0 ? 0 : 0.5 }

    /// The middle of the cell that `p` is in.
    public func center(nearest p: Point) -> Point {
        let row = (p.y / rowHeight).rounded()
        let near = [row - 1, row, row + 1].map {
            center(row: $0, column: (p.x / width - Self.shift(ofRow: $0)).rounded())
        }
        return near.min { $0.distance(to: p) < $1.distance(to: p) } ?? p
    }

    /// Calls `body` for each cell near `area`, with its middle, and the corners of the half of it from the top to the
    /// bottom on the right, seen from there. All the halves together are all the sides.
    public func centers(near area: Rect, _ body: (Point, [Point]) -> Void) {
        let half = [
            Point(x: 0, y: -side), Point(x: width / 2, y: -side / 2), Point(x: width / 2, y: side / 2),
            Point(x: 0, y: side),
        ]
        var row = (area.minY / rowHeight).rounded(.down) - 1
        while row <= (area.maxY / rowHeight).rounded(.up) + 1 {
            var column = (area.minX / width).rounded(.down) - 1
            while column <= (area.maxX / width).rounded(.up) {
                body(center(row: row, column: column), half)
                column += 1
            }
            row += 1
        }
    }
}
