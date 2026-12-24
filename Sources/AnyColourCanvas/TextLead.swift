import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

/// What goes before the text of a line: some space, and for lists a marker.
///
/// Markers are drawn beside the text rather than put into it, here and while typing, so places in the text stay
/// what they are.
public struct TextLead {
    /// Where the text starts, past the marker.
    public let indent: Double
    public let marker: TextMarker?
    /// When the line is due.
    public internal(set) var due: DueMark?

    /// How far each level is moved in, as a share of the text size.
    private static let step = 1.5

    /// One for each line; none at all when every line is an ordinary one. `width` is the room across for the text.
    public static func leads(of rich: RichText, width: Double) -> [Self] {
        var leads = undated(rich)
        let dated = leads.indices.compactMap { line in rich.line(line).due.map { (line, $0) } }
        guard !dated.isEmpty else { return leads }
        let (text, starts) = (TextLayout.typeset(rich, leads), rich.lineStarts)
        for (index, date) in dated {
            guard let look = leads[index].marker?.style else { continue }
            // Without the line break, unless there is nothing else.
            let end = index + 1 < starts.count ? max(starts[index] + 1, starts[index + 1] - 1) : text.length
            let words = text.attributedSubstring(from: NSRange(starts[index]..<end))
            leads[index].due = DueMark(
                date, style: look, beside: words, indent: leads[index].indent, across: width)
        }
        return leads
    }

    private static func undated(_ rich: RichText) -> [Self] {
        guard rich.formatting != nil || rich.style.list != .plain else { return [] }
        var spans = rich.spans[...]
        let numbers = rich.numbers
        return rich.lineStarts.enumerated().map { index, start in
            while spans.count > 1, let first = spans.first, first.range.upperBound <= start { spans.removeFirst() }
            let format = spans.first?.format ?? TextFormat()
            let line = rich.line(index)
            let sign = TextMarker(line, number: numbers[index], style: format.style(over: rich.style))
            return Self(indent: Double(line.level) * rich.style.size * step + (sign?.width ?? 0), marker: sign)
        }
    }
}

/// A bullet, a number or the box of a checklist line.
public struct TextMarker {
    enum Sign: Equatable {
        case words(String)
        case box(checked: Bool)
    }

    private static let bullets = ["•", "◦", "▪"]
    /// Sizes as shares of the text size.
    private static let boxSide = 0.86
    private static let boxGap = 0.4
    private static let capHeight = 0.72
    private static let boxLine = 0.08
    static let boxCorner = 0.2
    /// The tick, as shares of the box.
    static let tick = [CGPoint(x: 0.22, y: 0.52), CGPoint(x: 0.42, y: 0.72), CGPoint(x: 0.78, y: 0.3)]

    let sign: Sign
    let style: TextStyle
    /// Space the marker takes up, up to the text.
    public let width: Double

    public var isBox: Bool { if case .box = sign { true } else { false } }
    var lineWidth: Double { max(1, style.size * Self.boxLine) }

    init?(_ line: TextLine, number: Int?, style: TextStyle) {
        switch line.list {
        case .plain, nil: return nil
        case .bullet: sign = .words(Self.bullets[line.level % Self.bullets.count] + " ")
        case .numbered: sign = .words("\(number ?? 1). ")
        case .checklist: sign = .box(checked: line.checked == true)
        }
        var plain = style
        (plain.underline, plain.strikethrough, plain.highlight) = (nil, nil, nil)
        self.style = plain
        if case .words(let words) = sign {
            width = CTLineGetTypographicBounds(Self.line(words, plain), nil, nil, nil)
        } else {
            width = style.size * (Self.boxSide + Self.boxGap)
        }
    }

    private static func line(_ words: String, _ style: TextStyle) -> CTLine {
        CTLineCreateWithAttributedString(BoardRenderer.attributed(words, plain(style)))
    }

    private static func plain(_ style: TextStyle) -> TextStyle {
        var style = style
        style.list = .plain
        return style
    }

    /// The box, for a marker that starts at `start` on the line the letters stand on.
    public func box(at start: CGPoint) -> CGRect {
        let side = style.size * Self.boxSide
        return CGRect(x: start.x, y: start.y - (style.size * Self.capHeight + side) / 2, width: side, height: side)
    }

    /// The colour of the tick, which has to show up on a box filled with the text's colour.
    var tickColor: RGBA {
        let color = style.color
        return 0.299 * color.r + 0.587 * color.g + 0.114 * color.b > 0.55 ? .black : .white
    }

    /// Draws in a context whose y axis points down.
    public func draw(at start: CGPoint, in context: CGContext) {
        switch sign {
        case .words(let words): context.drawUpright(Self.line(words, style), at: start)
        case .box(let checked):
            context.saveGState()
            defer { context.restoreGState() }
            let box = box(at: start).insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
            let corner = box.width * Self.boxCorner
            context.setLineWidth(lineWidth)
            context.setStrokeColor(style.color.cgColor)
            context.setFillColor(style.color.cgColor)
            context.addPath(CGPath(roundedRect: box, cornerWidth: corner, cornerHeight: corner, transform: nil))
            context.drawPath(using: checked ? .fillStroke : .stroke)
            guard checked else { return }
            context.setStrokeColor(tickColor.cgColor)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.addLines(between: Self.tick(in: box))
            context.strokePath()
        }
    }

    static func tick(in box: CGRect) -> [CGPoint] {
        tick.map { CGPoint(x: box.minX + $0.x * box.width, y: box.minY + $0.y * box.height) }
    }
}

extension CGContext {
    /// Draws a line of text the right way up in a context whose y axis points down.
    func drawUpright(_ line: CTLine, at start: CGPoint) {
        saveGState()
        translateBy(x: start.x, y: start.y)
        scaleBy(x: 1, y: -1)
        textMatrix = .identity
        textPosition = .zero
        CTLineDraw(line, self)
        restoreGState()
    }
}
