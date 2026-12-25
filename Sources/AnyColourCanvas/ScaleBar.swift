import AnyColourCore
import CoreGraphics
import Foundation

/// The bar in a corner of a picture with a scale: a round length, and what it stands for.
///
/// It grows with the picture, like one printed on a map, and lies along its lower edge, however that is turned.
struct ScaleBar {
    /// The most of the width of the picture that it takes.
    private static let share = 0.3
    /// The size of the words, as a part of the shorter side.
    private static let wordShare = 0.04
    private static let readable = 10.0
    /// The picture shows through a little.
    static let plate = RGBA(r: 1, g: 1, b: 1, a: 0.85)

    let ground: Rect
    let corner: Double
    /// From the tick at one end to that at the other.
    let line: [Point]
    let lineWidth: Double
    let label: String
    let words: Rect
    let style: TextStyle

    /// `nil` when the picture has none.
    init?(_ picture: Picture, locale: Locale) {
        let frame = picture.frame
        guard let scale = picture.scale, let place = scale.bar, frame.width > 0, frame.height > 0 else { return nil }
        let meters = scale.width * picture.pageCrop.width / frame.width
        let unit = scale.unit.meters / meters
        let units = Self.round(atMost: Self.share * frame.width / unit)
        let length = units * unit
        guard length.isFinite, length > 0 else { return nil }
        label = "\(units.formatted(.number.locale(locale).precision(.significantDigits(1)))) \(scale.unit.symbol)"

        let side = min(frame.width, frame.height)
        let size = max(side * Self.wordShare, min(Self.readable, side / 4))
        style = TextStyle(size: size, bold: true, alignment: .center)
        let (pad, tick) = (size * 0.6, size * 0.4)
        let across = max(length, WordFit.width(of: label, size: size) * 1.1) + 2 * pad
        let down = size * 1.3 + tick + 1.5 * pad
        let isLeft = place == .topLeft || place == .bottomLeft
        let isTop = place == .topLeft || place == .topRight
        ground = Rect(
            x: isLeft ? frame.minX + pad : frame.maxX - pad - across,
            y: isTop ? frame.minY + pad : frame.maxY - pad - down, width: across, height: down)
        (corner, lineWidth) = (size * 0.3, size * 0.14)
        let (left, bottom) = (ground.midX - length / 2, ground.maxY - pad * 0.8)
        line = [
            Point(x: left, y: bottom - tick), Point(x: left, y: bottom), Point(x: left + length, y: bottom),
            Point(x: left + length, y: bottom - tick),
        ]
        // Words are set in from the edges of their box, and would be broken in a narrow one.
        let room = BoardRenderer.textInset + size
        words = Rect(
            x: ground.x, y: ground.y + pad * 0.4, width: across, height: size * 1.3
        ).insetBy(-room)
    }

    /// 1, 2 or 5 times a power of ten.
    private static func round(atMost most: Double) -> Double {
        let ten = pow(10, log10(most).rounded(.down))
        return ([5.0, 2].first { $0 * ten <= most } ?? 1) * ten
    }
}

extension BoardRenderer {
    func drawBar(on picture: Picture, in context: CGContext) {
        if let bar = ScaleBar(picture, locale: .current) { draw(bar, in: context) }
    }

    private func draw(_ bar: ScaleBar, in context: CGContext) {
        context.setFillColor(ScaleBar.plate.cgColor)
        context.addPath(
            CGPath(roundedRect: bar.ground.cgRect, cornerWidth: bar.corner, cornerHeight: bar.corner, transform: nil))
        context.fillPath()
        context.setStrokeColor(RGBA.black.cgColor)
        context.setLineWidth(bar.lineWidth)
        context.setLineJoin(.miter)
        context.addLines(between: bar.line.map { CGPoint(x: $0.x, y: $0.y) })
        context.strokePath()
        drawText(bar.label, bar.style, in: bar.words, centred: true, context: context)
    }
}

extension SVGWriter {
    mutating func draw(_ bar: ScaleBar) {
        body += "<rect\(Self.geometry(bar.ground)) rx=\"\(Self.number(bar.corner))\""
        body += "\(Self.paint("fill", ScaleBar.plate))/>"
        let points = bar.line.map { "\(Self.number($0.x)),\(Self.number($0.y))" }.joined(separator: " ")
        body += "<polyline points=\"\(points)\" fill=\"none\"\(Self.paint("stroke", .black))"
        body += " stroke-width=\"\(Self.number(bar.lineWidth))\"/>"
        text(bar.label, bar.style, in: bar.words, centred: true)
    }
}
