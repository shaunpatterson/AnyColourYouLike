import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

/// Formatted text broken into lines and put in its place on the board: for drawing it, for writing it as SVG and
/// for finding the box that was tapped. Coordinates are the board's, before the item is turned.
struct TextLayout {
    /// Part of one line that looks the same throughout.
    struct Piece {
        let words: String
        let x: Double
        let width: Double
        let style: TextStyle
        let link: String?
    }

    struct Line {
        let line: CTLine
        /// Where the line starts and its letters stand.
        let origin: CGPoint
        let pieces: [Piece]
    }

    private static let highlightRise = 0.95
    private static let highlightHeight = 1.2
    private static let strikeRise = 0.27
    private static let strikeWidth = 14.0
    /// Makes Core Text lay out a last line with nothing on it, which has a marker all the same.
    private static let filler = "\u{200B}"

    let lines: [Line]
    let markers: [(marker: TextMarker, start: CGPoint)]
    let dues: [(mark: DueMark, start: CGPoint)]
    let alignment: TextStyle.Alignment

    /// Whether there is anything here that Core Text does not draw by itself. All other text is drawn as it always was.
    static func isNeeded(for style: TextStyle, _ formatting: TextFormatting?) -> Bool {
        formatting != nil || style.strikethrough == true || style.highlight != nil
    }

    /// `nil` when there is nothing to draw, or no room.
    init?(_ rich: RichText, in frame: Rect, centred: Bool) {
        let box = frame.insetBy(BoardRenderer.textInset)
        let leads = TextLead.leads(of: rich, width: box.width)
        guard box.width > 0, box.height > 0, !rich.text.isEmpty || leads.contains(where: { $0.marker != nil }) else {
            return nil
        }
        let setter = CTFramesetterCreateWithAttributedString(Self.typeset(rich, leads))
        let fitted =
            CTFramesetterSuggestFrameSizeWithConstraints(
                setter, CFRange(), nil, CGSize(width: box.width, height: .greatestFiniteMagnitude), nil
            ).height.rounded(.up) + (leads.last?.due?.room ?? 0)
        // As for plain text: what is too tall spills over, evenly when centred and downwards otherwise.
        let height = centred ? fitted : max(box.height, fitted)
        let top = centred ? box.midY - fitted / 2 : box.y
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: box.width, height: height), transform: nil)
        let laid = CTFramesetterCreateFrame(setter, CFRange(), path, nil)
        let found = CTFrameGetLines(laid) as? [CTLine] ?? []
        var origins = [CGPoint](repeating: .zero, count: found.count)
        CTFrameGetLineOrigins(laid, CFRange(), &origins)

        let starts = rich.lineStarts
        var spans = rich.spans[...]
        var marks: [(TextMarker, CGPoint)] = []
        // Where the last words of each line of the text stand.
        var ends: [CGPoint] = []
        var next = 0
        lines = zip(found, origins).map { line, place in
            let origin = CGPoint(x: box.x + place.x, y: top + height - place.y)
            let range = CTLineGetStringRange(line)
            if next < starts.count, starts[next] == range.location {
                if next < leads.count, let marker = leads[next].marker {
                    marks.append((marker, CGPoint(x: origin.x - marker.width, y: origin.y)))
                }
                next += 1
                ends.append(origin)
            } else if !ends.isEmpty {
                ends[ends.count - 1] = origin
            }
            while let first = spans.first, first.range.upperBound <= range.location { spans = spans.dropFirst() }
            return Line(line: line, origin: origin, pieces: Self.pieces(of: line, at: origin.x, in: rich, spans))
        }
        (markers, alignment) = (marks, rich.style.alignment)
        dues = zip(leads, ends).compactMap { lead, end in
            lead.due.map { ($0, CGPoint(x: box.x + $0.x, y: end.y + $0.drop)) }
        }
    }

    static func typeset(_ rich: RichText, _ leads: [TextLead]) -> NSAttributedString {
        let starts = rich.lineStarts
        let endsEmpty = starts.last == rich.length && leads.last?.marker != nil
        let result = NSMutableAttributedString(
            string: BoardRenderer.broken(rich.text, splitting: false) + (endsEmpty ? filler : ""))
        result.setAttributes(
            BoardRenderer.attributes(rich.style, indent: 0), range: NSRange(location: 0, length: result.length))
        for span in rich.spans where span.format != TextFormat() {
            result.setAttributes(
                BoardRenderer.attributes(rich.shownStyle(span.format), indent: 0), range: NSRange(span.range))
        }
        let key = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
        for (index, lead) in leads.enumerated() where lead.indent > 0 {
            let end = index + 1 < starts.count ? starts[index + 1] : result.length
            // Under the last line there is no other text to keep away.
            let room = index + 1 < starts.count ? lead.due?.room ?? 0 : 0
            let paragraph = BoardRenderer.paragraph(rich.style.alignment, indent: lead.indent, room: room)
            result.addAttributes([key: paragraph], range: NSRange(starts[index]..<end))
        }
        return result
    }

    private static func pieces(
        of line: CTLine, at x: Double, in rich: RichText, _ spans: ArraySlice<RichText.Span>
    ) -> [Piece] {
        let range = CTLineGetStringRange(line)
        let units = rich.text.utf16
        let from = units.index(units.startIndex, offsetBy: min(range.location, rich.length))
        let to = units.index(from, offsetBy: min(range.length, rich.length - min(range.location, rich.length)))
        var words = rich.text[from..<to]
        while words.last?.isWhitespace == true { words.removeLast() }
        let shown = range.location..<(range.location + words.utf16.count)
        return spans.prefix { $0.range.lowerBound < shown.upperBound }.map { span in
            let own = span.range.clamped(to: shown)
            let start = units.index(from, offsetBy: own.lowerBound - range.location)
            let left = CTLineGetOffsetForStringIndex(line, own.lowerBound, nil)
            return Piece(
                words: String(rich.text[start..<units.index(start, offsetBy: own.count)]), x: x + left,
                width: CTLineGetOffsetForStringIndex(line, own.upperBound, nil) - left,
                style: rich.shownStyle(span.format), link: span.format.link)
        }
    }

    // MARK: Drawing

    static func highlight(of piece: Piece, at origin: CGPoint) -> CGRect {
        let size = piece.style.size
        return CGRect(
            x: piece.x, y: origin.y - size * highlightRise, width: piece.width, height: size * highlightHeight)
    }

    func draw(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        for line in lines {
            for piece in line.pieces {
                guard let color = piece.style.highlight else { continue }
                context.setFillColor(color.cgColor)
                context.fill(Self.highlight(of: piece, at: line.origin))
            }
            context.drawUpright(line.line, at: line.origin)
            for piece in line.pieces where piece.style.strikethrough == true {
                let size = piece.style.size
                let y = line.origin.y - size * Self.strikeRise
                context.setStrokeColor(piece.style.color.cgColor)
                context.setLineWidth(max(1, size / Self.strikeWidth))
                context.strokeLineSegments(
                    between: [CGPoint(x: piece.x, y: y), CGPoint(x: piece.x + piece.width, y: y)])
            }
        }
        for (marker, start) in markers { marker.draw(at: start, in: context) }
        for (mark, start) in dues { mark.draw(at: start, in: context) }
    }
}

public extension BoardRenderer {
    /// The middle of the box of a checklist line on the board.
    static func place(ofCheckBox line: Int, in item: Item) -> Point? {
        guard let rich = item.content.richText, rich.lineStarts.indices.contains(line),
            rich.line(line).list == .checklist,
            let layout = TextLayout(rich, in: item.frame, centred: item.content.centresText)
        else { return nil }
        let earlier = (0..<line).count { rich.line($0).list == .checklist }
        guard let (marker, start) = layout.markers.filter(\.marker.isBox).dropFirst(earlier).first else { return nil }
        let box = marker.box(at: start)
        return Point(x: box.midX, y: box.midY).rotated(by: item.rotation, around: item.frame.center)
    }

    /// The checklist line whose box is at `p`, or no further than `reach` from its middle. The text beside a box is
    /// not part of it.
    static func checkBox(in item: Item, at p: Point, reach: Double) -> Int? {
        guard let rich = item.content.richText, rich.formatting != nil else { return nil }
        let boxes = rich.lineStarts.indices.filter { rich.line($0).list == .checklist }
        guard !boxes.isEmpty else { return nil }
        let layout = TextLayout(rich, in: item.frame, centred: item.content.centresText)
        let place = p.rotated(by: -item.rotation, around: item.frame.center)
        let found = zip(boxes, (layout?.markers ?? []).filter(\.marker.isBox)).map { line, mark in
            (line: line, box: mark.marker.box(at: mark.start), end: mark.start.x + mark.marker.width)
        }
        return
            found.filter { _, box, end in
                (min(box.minX, box.midX - reach)...end).contains(place.x)
                    && abs(place.y - box.midY) <= max(reach, box.height / 2)
            }
            .min { abs(place.y - $0.box.midY) < abs(place.y - $1.box.midY) }?.line
    }
}
