import AnyColourCore
import Foundation

/// The background of a page that goes on beyond the board, however large its window is.
extension SVGWriter {
    /// How far the background goes on, in lengths of the board.
    private static let margin = 20.0
    /// Browsers without scripts show the pattern as it suits a window about this wide. The script of a page then
    /// does as `BoardRenderer.drawPaper` does.
    private static let window = 1_200.0
    private static let leastSpacing = 12.0

    mutating func background(of board: Board, around area: Rect, showsPaper: Bool) {
        let all = area.insetBy(-Self.margin * max(area.width, area.height))
        body += "<rect\(Self.geometry(all))\(Self.paint("fill", board.background))/>\n"
        guard showsPaper else { return }
        let spacing = board.gridSpacing
        let zoom = min(1, Self.window / max(area.width, area.height))
        var times = 1.0
        while spacing * zoom * times < Self.leastSpacing { times *= 2 }
        let isDim = board.background.isDim
        for (index, pattern) in PaperPattern.of(board.paper ?? .dots, spacing: spacing).enumerated() {
            let tile = pattern.tile
            let place =
                "rotate(\(Self.number(pattern.turn))) scale(\(Self.number(times)))"
                + " translate(\(Self.number(tile.x)) \(Self.number(tile.y)))"
            let back = [-tile.x, -tile.y].map(Self.number).joined(separator: " ")
            let ink = RGBA(r: isDim ? 1 : 0, g: isDim ? 1 : 0, b: isDim ? 1 : 0, a: pattern.strength)
            body += """
                <pattern id="paper\(index)" patternUnits="userSpaceOnUse" data-spacing="\(Self.number(spacing))" \
                width="\(Self.number(tile.width))" height="\(Self.number(tile.height))" \
                patternTransform="\(place)">\
                <path transform="translate(\(back))" d="\(Self.data(pattern.lines))" \
                data-width="\(Self.number(pattern.width))" stroke-width="\(Self.number(pattern.width / zoom / times))" \
                stroke-linecap="square" fill="none"\(Self.paint("stroke", ink))/></pattern>\
                <rect\(Self.geometry(all)) fill="url(#paper\(index))"/>

                """
        }
        // A page has paper of its own.
        for page in board.visibleItems where page.isPage {
            body += "<rect\(Self.geometry(page.frame))\(Self.turn(page))\(Self.paint("fill", board.background))/>\n"
        }
    }
}

/// Lines, dots or cells in a tile that fits onto itself on every side.
private struct PaperPattern {
    /// The part of the board that is repeated. Its edges are kept off the lines, which would be cut in two.
    var tile: Rect
    var lines: [PathElement]
    /// Degrees clockwise.
    var turn = 0.0
    var width = 1.0
    var strength = 0.1

    /// One over the other they make the paper.
    static func of(_ paper: Paper, spacing: Double) -> [Self] {
        switch paper {
        case .dots:
            // All but nothing long, and so as long as it is wide. Safari makes rounds of what has no length at all.
            let dot: [PathElement] = [.move(x: -0.005, y: 0), .line(x: 0.005, y: 0)]
            return [Self(tile: square(spacing), lines: dot, width: 1.5, strength: 0.18)]
        case .lines: return ruled(spacing, turned: [0])
        case .grid: return ruled(spacing, turned: [0, 90])
        case .isometric: return ruled(spacing, turned: [0, 60, -60])
        case .hexagons: return [hexagons(spacing)]
        }
    }

    private static func square(_ side: Double) -> Rect { Rect(x: -side / 2, y: -side / 2, width: side, height: side) }

    private static func ruled(_ spacing: Double, turned angles: [Double]) -> [Self] {
        let line: [PathElement] = [.move(x: -spacing, y: 0), .line(x: spacing, y: 0)]
        return angles.map { Self(tile: square(spacing), lines: line, turn: $0) }
    }

    private static func hexagons(_ spacing: Double) -> Self {
        let across = spacing * 3
        // Several rows, because Safari rounds the size of a tile, and the cells must stay under the tokens on them.
        let part = Rect(x: -across / 4, y: -across / 4, width: across, height: across * 3.0.squareRoot() * 4)
        var sides: [PathElement] = []
        HexGrid(spacing: spacing).centers(near: part) { center, corners in
            for (i, corner) in corners.enumerated() {
                let spot = center + corner
                sides.append(i == 0 ? .move(x: spot.x, y: spot.y) : .line(x: spot.x, y: spot.y))
            }
        }
        return Self(tile: part, lines: sides)
    }
}
