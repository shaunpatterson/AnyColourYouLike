import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

/// The date of a checklist line, drawn after its last words, or under them where there is no room beside.
///
/// It is drawn next to the text rather than put into it, like the markers of lists.
public struct DueMark {
    /// Sizes as shares of the size of the date, which is a share of the text's.
    private static let share = 0.8
    private static let padding = 0.4
    private static let height = 1.4
    private static let capHeight = 0.72
    /// Between the words and the date, as a share of the text size.
    private static let gap = 0.4
    private static let space = 0.15
    private static let tint = 0.12
    /// Far more than any line needs: Core Text leaves out what does not fit.
    private static let tallest = 1e6

    let words: String
    let style: TextStyle
    private let line: CTLine
    private let width: Double
    /// Where it starts, from the left of the text.
    public let x: Double
    /// How far down its letters stand from those of the line's last words.
    public let drop: Double
    /// The space it takes up under the words.
    public let room: Double

    private var size: Double { style.size }
    var background: RGBA { RGBA(r: style.color.r, g: style.color.g, b: style.color.b, a: style.color.a * Self.tint) }

    /// `text` is the one line, as it is typeset, and `across` the room for it.
    init(_ due: DueDate, style: TextStyle, beside text: NSAttributedString, indent: Double, across: Double) {
        var small = TextStyle(size: style.size * Self.share, color: style.color, font: style.font)
        small.list = .plain
        self.style = small
        words = due.words
        line = CTLineCreateWithAttributedString(BoardRenderer.attributed(words, small))
        width = CTLineGetTypographicBounds(line, nil, nil, nil) + 2 * Self.padding * small.size

        let last = Self.lastLine(of: text, across: across)
        let end = last.x + last.width
        let start = end + style.size * Self.gap
        if across - start >= width {
            (x, drop, room) = (start, 0, 0)
            return
        }
        // Under the words, to the same side as they are.
        let loose = across - indent - last.width
        let side = loose > 1 ? min(max((last.x - indent) / loose, 0), 1) : 0
        x = indent + max(0, across - indent - width) * side
        drop = last.descent + small.size * (Self.space + (Self.height + Self.capHeight) / 2)
        room = small.size * (Self.height + 2 * Self.space)
    }

    private struct LastLine {
        var x = 0.0
        let width: Double
        var descent = 0.0
    }

    /// Where the last of the lines that some text is broken into has its words.
    private static func lastLine(of text: NSAttributedString, across: Double) -> LastLine {
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: max(across, 1), height: tallest), transform: nil)
        let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(text), CFRange(), path, nil)
        guard let lines = CTFrameGetLines(frame) as? [CTLine], let last = lines.last else {
            return LastLine(width: across)
        }
        var origin = CGPoint.zero
        CTFrameGetLineOrigins(frame, CFRange(location: lines.count - 1, length: 1), &origin)
        var descent: CGFloat = 0
        let whole = CTLineGetTypographicBounds(last, nil, &descent, nil)
        return LastLine(x: origin.x, width: max(0, whole - CTLineGetTrailingWhitespaceWidth(last)), descent: descent)
    }

    /// The shape behind a date whose letters stand on a line starting at `start`.
    func box(at start: CGPoint) -> CGRect {
        CGRect(
            x: start.x, y: start.y - size * (Self.capHeight + Self.height) / 2, width: width,
            height: size * Self.height)
    }

    func letters(at start: CGPoint) -> CGPoint { CGPoint(x: start.x + size * Self.padding, y: start.y) }

    /// Draws in a context whose y axis points down. `start` is where the box begins, on the line the letters stand on.
    public func draw(at start: CGPoint, in context: CGContext) {
        let shape = box(at: start)
        context.saveGState()
        context.setFillColor(background.cgColor)
        context.addPath(
            CGPath(roundedRect: shape, cornerWidth: shape.height / 2, cornerHeight: shape.height / 2, transform: nil))
        context.fillPath()
        context.restoreGState()
        context.drawUpright(line, at: letters(at: start))
    }
}

public extension DueDate {
    /// As it is written on the board: in the person's own language and calendar.
    var words: String {
        words(today: Self(.now, hasTime: false, in: .current), calendar: .current, locale: .current)
    }
}
