import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

/// Words beside a line, and arrowheads other than the usual one.
extension BoardRenderer {
    /// Black or white, whichever can be read on the canvas.
    static func ink(on canvas: RGBA) -> RGBA {
        0.299 * canvas.r + 0.587 * canvas.g + 0.114 * canvas.b > 0.5 ? .black : .white
    }

    /// Draws the words of a line beside it. What is behind them, such as the lines of others, is left out.
    func draw(beside connector: Connector, in context: CGContext) {
        guard let label = connector.label, !label.isEmpty else { return }
        var style = Connector.besideStyle
        style.color = Self.ink(on: canvas)
        let setter = CTFramesetterCreateWithAttributedString(Self.attributed(label, style))
        let room = CGSize(width: connector.besideWidth, height: .greatestFiniteMagnitude)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, room, nil)
        let place = connector.besideBox(width: size.width.rounded(.up), height: size.height.rounded(.up))
        let box = place.cgRect
        guard box.minX.isFinite, box.minY.isFinite, box.width > 0, box.height > 0 else { return }
        context.setFillColor(canvas.cgColor)
        context.fill(box.insetBy(dx: -3, dy: 0))
        // `drawText` leaves the margin that boxes have.
        drawText(label, style, in: place.insetBy(-Self.textInset), centred: true, context: context)
    }

    /// Draws things that are on no board, with no ink among them, back to front.
    public func drawAlone(_ items: [Item], on canvas: RGBA, in context: CGContext) {
        var renderer = self
        renderer.canvas = dark ? Self.darkBackground : canvas
        for item in items { renderer.draw(dark ? Self.adapted(item) : item, in: context) }
        renderer.drawTitles(of: items.filter(\.isContainer), on: canvas, unit: 1, in: context)
    }

    /// The strokes of an open arrowhead or of a cross at the end of a line that comes from `previous`.
    static func strokes(of tip: Connector.Tip, at end: Point, from previous: Point, length: Double) -> [[Point]] {
        let angle = atan2(end.y - previous.y, end.x - previous.x)
        // So far back along the line, and so far to its side.
        func point(_ back: Double, _ side: Double) -> Point {
            Point(
                x: end.x - back * cos(angle) - side * sin(angle), y: end.y - back * sin(angle) + side * cos(angle))
        }
        let half = length * 0.45
        switch tip {
        case .filled: return []
        case .open: return [[point(length * 0.9, -half), end, point(length * 0.9, half)]]
        case .cross:
            return [
                [point(length + half, -half), point(length - half, half)],
                [point(length + half, half), point(length - half, -half)],
            ]
        }
    }

    /// All strokes for the ends of a line that have an arrowhead.
    static func strokes(at ends: Connector, along points: [Point]) -> [[Point]] {
        guard let tip = ends.tip, tip != .filled, points.count > 1 else { return [] }
        let length = arrowLength + ends.lineWidth
        var strokes: [[Point]] = []
        if ends.end.arrow {
            strokes += Self.strokes(
                of: tip, at: points[points.count - 1], from: points[points.count - 2], length: length)
        }
        if ends.start.arrow { strokes += Self.strokes(of: tip, at: points[0], from: points[1], length: length) }
        return strokes
    }

    func draw(tipsOf connector: Connector, in context: CGContext) {
        for stroke in Self.strokes(at: connector, along: connector.polyline) {
            context.addLines(between: stroke.map { CGPoint(x: $0.x, y: $0.y) })
        }
        context.strokePath()
    }
}

extension SVGWriter {
    mutating func draw(beside connector: Connector) {
        guard let label = connector.label, !label.isEmpty else { return }
        var style = Connector.besideStyle
        style.color = BoardRenderer.ink(on: canvas)
        let setter = CTFramesetterCreateWithAttributedString(BoardRenderer.attributed(label, style))
        let room = CGSize(width: connector.besideWidth, height: .greatestFiniteMagnitude)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, room, nil)
        let box = connector.besideBox(width: size.width.rounded(.up), height: size.height.rounded(.up))
        body += "<rect\(Self.geometry(box))\(Self.paint("fill", canvas))/>"
        // `text` leaves the margin that boxes have.
        text(label, style, in: box.insetBy(-BoardRenderer.textInset), centred: true)
    }

    mutating func draw(tipsOf connector: Connector) {
        for stroke in BoardRenderer.strokes(at: connector, along: connector.polyline) {
            let points = stroke.map { "\(Self.number($0.x)),\(Self.number($0.y))" }.joined(separator: " ")
            body += "<polyline points=\"\(points)\" fill=\"none\"\(Self.paint("stroke", connector.color))"
            body += " stroke-width=\"\(Self.number(connector.lineWidth))\" stroke-linecap=\"round\"/>"
        }
    }
}
