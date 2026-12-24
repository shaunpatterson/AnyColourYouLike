import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Rubbing out part of a line. What it takes is checked against Core Graphics, not against its own arithmetic.
@MainActor
enum EraserTarget {
    /// A place on a stroke, in its own coordinates, and where that is on the board.
    private struct Spot {
        var own: CGPoint
        var onBoard: Point
        var isMiddle: Bool
    }

    static func eraser(_ choices: Choices, _: URL) throws {
        var stroke = choices.stroke()
        stroke.transform = transform(choices)
        let editor = Editor(board: Board(title: "", items: [Item(content: .ink([stroke]))]))
        try choices.several(upTo: 8) { _ in
            guard case .ink(let ink) = editor.board.items.first?.content, let before = ink.first else { return }
            let mark = mark(on: before, choices)
            choices.note("\(before.inkType) \(before.transform) \(mark)")
            editor.erase(mark, onlyMarker: false, cutter: Stroke.cutter)
            var after: Stroke?
            if case .ink(let left) = editor.board.items.first?.content { after = left.first }
            try check(before, after, mark)
            try Checks.canBeRead(editor.board, "after rubbing out")
            if choices.once(in: 12) { try looksRight(before, after, mark) }
        }
        while editor.canUndo { editor.undo() }
        try require(editor.board.items.first?.content == .ink([stroke]), "undo did not bring the line back")
    }

    // MARK: Samples

    private static func transform(_ choices: Choices) -> Stroke.Transform {
        let (size, turn, at) = (choices.pick([1, 0.1, 0.5, 3, 20]), choices.number(-3...3), choices.point())
        let (cosine, sine) = (size * cos(turn), size * sin(turn))
        return choices.pick([
            .init(a: 1, b: 0, c: 0, d: 1, tx: at.x, ty: at.y), .init(a: size, b: 0, c: 0, d: size, tx: at.x, ty: at.y),
            .init(a: cosine, b: sine, c: -sine, d: cosine, tx: at.x, ty: at.y),
            .init(a: -size, b: 0, c: 0, d: 1, tx: at.x, ty: at.y), .init(a: 1, b: 0, c: size, d: 1, tx: at.x, ty: at.y),
            .init(a: size, b: 0, c: 0, d: 0.01, tx: at.x, ty: at.y), .init(a: 0, b: 0, c: 0, d: 0, tx: at.x, ty: at.y),
        ])
    }

    private static func mark(on stroke: Stroke, _ choices: Choices) -> EraserMark {
        let radius = choices.pick([5, 12, 28, 0.6, 1_000])
        let start = choices.once(in: 10) ? choices.point() : choices.pick(spots(on: stroke)).onBoard
        let step = Point(x: choices.number(-60...60), y: choices.number(-60...60))
        return EraserMark(from: start, to: choices.once(in: 3) ? start : start + step, radius: radius)
    }

    // MARK: Checks

    private static func check(_ before: Stroke, _ after: Stroke?, _ mark: EraserMark) throws {
        if var same = after {
            same.mask = before.mask
            try require(same == before, "rubbing out changed more of a line than what shows")
        }
        let (was, isNow) = (before.mask.map(path), after?.mask.map(path))
        for spot in spots(on: before) {
            let there = before.mask == nil ? true : isIn(was, spot.own, before.mask)
            let still = after == nil ? false : after?.mask == nil ? true : isIn(isNow, spot.own, after?.mask)
            // On an edge, either will do.
            guard let there, let still else { continue }
            try require(there || !still, "rubbing out added ink")
            let away = distance(from: spot.onBoard, toSegment: mark.from, mark.to)
            // How far the edge of a line reaches is only looked at closely while it is as wide in every direction.
            if away < mark.radius * 0.95, spot.isMiddle || isUniform(before.transform) {
                try require(!still, "ink stays under the eraser, \(place(spot))")
            }
            if away > mark.radius * 1.05, spot.isMiddle {
                try require(still || !there, "ink went beside the eraser")
            }
        }
    }

    private static func isUniform(_ t: Stroke.Transform) -> Bool {
        abs(hypot(t.a, t.b) - hypot(t.c, t.d)) < 1e-9 && abs(t.a * t.c + t.b * t.d) < 1e-9
    }

    private static func place(_ spot: Spot) -> String { spot.isMiddle ? "in the middle of a line" : "at its edge" }

    /// `nil` too close to an edge to tell.
    private static func isIn(_ path: CGPath?, _ p: CGPoint, _ mask: Stroke.Mask?) -> Bool? {
        guard let path, let mask else { return nil }
        let near = CGFloat(0.3)
        let steps: [CGPoint] = [
            .zero, CGPoint(x: near, y: 0), CGPoint(x: -near, y: 0), CGPoint(x: 0, y: near), CGPoint(x: 0, y: -near),
        ]
        let around = steps.map { step in
            path.contains(CGPoint(x: p.x + step.x, y: p.y + step.y), using: mask.evenOdd ? .evenOdd : .winding)
        }
        return Set(around).count == 1 ? around[0] : nil
    }

    private static func spots(on stroke: Stroke) -> [Spot] {
        let t = stroke.transform
        return stroke.points.indices.flatMap { i -> [Spot] in
            let (a, b) = (stroke.points[i], stroke.points[min(i + 1, stroke.points.count - 1)])
            let reach = min(a.width, a.height) * 0.4
            return [0, 0.25, 0.5, 0.75].flatMap { share in
                [(0, 0), (reach, 0), (-reach, 0), (0, reach), (0, -reach)].map { across, down in
                    let own = CGPoint(x: a.x + (b.x - a.x) * share + across, y: a.y + (b.y - a.y) * share + down)
                    return Spot(
                        own: own,
                        onBoard: Point(
                            x: t.a * own.x + t.c * own.y + t.tx, y: t.b * own.x + t.d * own.y + t.ty),
                        isMiddle: across == 0 && down == 0)
                }
            }
        }
    }

    private static func path(_ mask: Stroke.Mask) -> CGPath {
        let path = CGMutablePath()
        for element in mask.elements {
            let c = element.coordinates
            switch element {
            case .move: path.move(to: CGPoint(x: c[0], y: c[1]))
            case .line: path.addLine(to: CGPoint(x: c[0], y: c[1]))
            case .quad: path.addQuadCurve(to: CGPoint(x: c[2], y: c[3]), control: CGPoint(x: c[0], y: c[1]))
            case .cubic:
                path.addCurve(
                    to: CGPoint(x: c[4], y: c[5]), control1: CGPoint(x: c[0], y: c[1]),
                    control2: CGPoint(x: c[2], y: c[3]))
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    // MARK: Pictures

    /// PencilKit has to draw no more than before, and the same as before away from the eraser.
    private static func looksRight(_ before: Stroke, _ after: Stroke?, _ mark: EraserMark) throws {
        let area = before.bounds.insetBy(-20)
        guard area.width < 1_000, area.height < 1_000 else { return }
        let (old, new) = (try Raster(before, area), try Raster(after, area))
        // PencilKit draws the edges of a cut line up to a point, here two pixels, beside where they were. Its ends and
        // turns it draws a little longer, as it cuts them short on a line that is whole.
        let (slack, line, mask) = (40, before.boardPoints, before.mask.map(path))
        let t = before.transform
        let toBoard = CGAffineTransform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)
        // One squashed to nothing is not drawn.
        guard abs(t.a * t.d - t.b * t.c) > 1e-12 else { return }
        let toStroke = toBoard.inverted()
        let width = before.points.reduce(0) { max($0, $1.width) } * max(hypot(t.a, t.b), hypot(t.c, t.d))
        for y in 2..<max(2, min(old.height, new.height) - 2) {
            for x in 2..<max(2, min(old.width, new.width) - 2) {
                let (was, isNow) = (old.around(x, y), new[x, y])
                if (was.darkest - slack...was.lightest + slack).contains(isNow) { continue }
                let p = Point(
                    x: area.x + (Double(x) + 0.5) / Double(old.width) * area.width,
                    y: area.y + (Double(y) + 0.5) / Double(old.height) * area.height)
                if isNow < was.darkest {
                    let own = CGPoint(x: p.x, y: p.y).applying(toStroke)
                    let isLeft = mask == nil || isIn(mask, own, before.mask) != false
                    let isOnLine = line.indices.contains { i in
                        distance(from: p, toSegment: line[i], line[min(i + 1, line.count - 1)]) < width + 2
                    }
                    try require(isLeft && isOnLine, "ink was added at \(x), \(y): \(was), \(isNow)")
                } else {
                    let isBeside = distance(from: p, toSegment: mark.from, mark.to) > mark.radius + 3
                    // A last speck may go with the rest.
                    try require(!isBeside || after == nil, "ink beside the eraser went at \(x), \(y): \(was), \(isNow)")
                }
            }
        }
    }

    /// The shades of a stroke on white.
    private struct Raster {
        let width, height: Int
        private let bytes: [UInt8]

        @MainActor
        init(_ stroke: Stroke?, _ area: Rect) throws {
            let board = Board(title: "", items: stroke.map { [Item(content: .ink([$0]))] } ?? [])
            guard let image = Exporter.decode(try Exporter.png(board, rect: area)) else {
                throw Broken("a stroke cannot be drawn")
            }
            (width, height) = (image.width, image.height)
            var shades = [UInt8](repeating: 255, count: width * height)
            shades.withUnsafeMutableBytes { buffer in
                let context = CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.none.rawValue)
                context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            bytes = shades
        }

        subscript(x: Int, y: Int) -> Int { Int(bytes[y * width + x]) }

        func around(_ x: Int, _ y: Int) -> (darkest: Int, lightest: Int) {
            var (darkest, lightest) = (255, 0)
            for row in y - 2...y + 2 {
                for column in x - 2...x + 2 {
                    darkest = min(darkest, self[column, row])
                    lightest = max(lightest, self[column, row])
                }
            }
            return (darkest, lightest)
        }
    }
}
