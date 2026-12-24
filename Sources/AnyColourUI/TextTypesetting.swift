import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

#if canImport(AppKit)
    import AppKit

    private typealias PlatformFont = NSFont
    private typealias PlatformColor = NSColor
#else
    import UIKit

    private typealias PlatformFont = UIFont
    private typealias PlatformColor = UIColor
#endif

/// What the Mac's and the iPad's text views have in common: they show formatted text, with the markers of lists
/// beside it, and report typing. The words on the board are the real ones; a text view only shows them.
@MainActor
final class TextTypesetting {
    let storage = NSTextStorage()
    let layout = NSLayoutManager()
    let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
    private let session: TextSession
    private var leads: [TextLead] = []
    private var starts: [Int] = []
    private(set) var typing: [NSAttributedString.Key: Any] = [:]
    private var typingAscent = 0.0
    /// Screen points to the board unit.
    private var scale = 1.0

    init(session: TextSession) {
        self.session = session
        container.lineFragmentPadding = 0
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
    }

    // MARK: From the board to the screen

    /// Shows the words as they now are. `next` is the style of the next letter typed.
    /// Returns whether something other than this text view has changed them.
    func show(_ rich: RichText, next: TextStyle, caret: Int, scale: Double) -> Bool {
        self.scale = scale
        (leads, starts) = (TextLead.leads(of: rich), rich.lineStarts)
        let wanted = attributed(rich)
        let changed = !storage.string.utf16.elementsEqual(rich.text.utf16)
        storage.beginEditing()
        if changed { storage.setAttributedString(wanted) } else { restyle(as: wanted) }
        storage.endEditing()
        let line = max(1, starts.count { $0 <= caret }) - 1
        typing = attributes(
            next, rich.style.alignment, indent: leads.indices.contains(line) ? leads[line].indent : 0)
        typingAscent = CTFontGetAscent(font(for: next))
        return changed
    }

    private func attributed(_ rich: RichText) -> NSAttributedString {
        let result = NSMutableAttributedString(string: rich.text)
        let alignment = rich.style.alignment
        for span in rich.spans {
            result.setAttributes(attributes(rich.shownStyle(span.format), alignment), range: NSRange(span.range))
        }
        for (index, lead) in leads.enumerated() where lead.indent > 0 {
            let end = index + 1 < starts.count ? starts[index + 1] : result.length
            let paragraph = paragraph(alignment, indent: lead.indent)
            result.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(starts[index]..<end))
        }
        return result
    }

    /// Touches only what differs: laying text out again is slow, and disturbs the cursor.
    private func restyle(as wanted: NSAttributedString) {
        wanted.enumerateAttributes(in: NSRange(location: 0, length: wanted.length)) { attributes, range, _ in
            let same = storage.attributedSubstring(from: range).isEqual(to: wanted.attributedSubstring(from: range))
            if !same { storage.setAttributes(attributes, range: range) }
        }
    }

    private func attributes(
        _ style: TextStyle, _ alignment: TextStyle.Alignment, indent: Double = 0
    ) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font(for: style) as PlatformFont,
            .foregroundColor: Self.color(style.color), .paragraphStyle: paragraph(alignment, indent: indent),
        ]
        if style.underline == true { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if style.strikethrough == true { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        if let highlight = style.highlight { attributes[.backgroundColor] = Self.color(highlight) }
        return attributes
    }

    /// The board's font magnified. A bigger size of it would not do: letters are narrower for their height the bigger
    /// the size, and the lines would break in other places than on the canvas.
    private func font(for style: TextStyle) -> CTFont {
        let font = BoardRenderer.font(for: style)
        guard scale != 1 else { return font }
        var matrix = CGAffineTransform(scaleX: scale, y: scale)
        return CTFontCreateCopyWithAttributes(font, style.size, &matrix, nil)
    }

    private static func color(_ color: RGBA) -> PlatformColor {
        #if canImport(AppKit)
            NSColor(cgColor: color.cgColor) ?? .textColor
        #else
            UIColor(cgColor: color.cgColor)
        #endif
    }

    private func paragraph(_ alignment: TextStyle.Alignment, indent: Double) -> NSParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment =
            switch alignment {
            case .leading: .natural
            case .center: .center
            case .trailing: .right
            }
        (paragraph.firstLineHeadIndent, paragraph.headIndent) = (indent * scale, indent * scale)
        return paragraph
    }

    func height(forWidth width: Double) -> Double {
        if container.size.width != width {
            container.size = CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        }
        layout.ensureLayout(for: container)
        return layout.usedRect(for: container).height.rounded(.up)
    }

    // MARK: Markers

    /// Where a marker starts, on the line its letters stand on, in board units from the corner of the text.
    private func start(ofMarker marker: TextMarker, line: Int) -> CGPoint {
        layout.ensureLayout(for: container)
        var place: CGPoint
        if starts[line] < storage.length {
            let glyph = layout.glyphIndexForCharacter(at: starts[line])
            let box = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            place = layout.location(forGlyphAt: glyph)
            (place.x, place.y) = (place.x + box.minX, place.y + box.minY)
        } else {
            // The empty last line has no letters to go by.
            let used = layout.extraLineFragmentUsedRect
            place = CGPoint(x: max(used.minX, leads[line].indent * scale), y: used.minY + typingAscent)
        }
        return CGPoint(x: place.x / scale - marker.width, y: place.y / scale)
    }

    private struct Placed {
        let line: Int
        let marker: TextMarker
        let start: CGPoint
    }

    private var markers: [Placed] {
        // Typing may have run ahead of what was last shown.
        leads.enumerated().compactMap { line, lead in
            guard let marker = lead.marker, starts[line] <= storage.length else { return nil }
            return Placed(line: line, marker: marker, start: start(ofMarker: marker, line: line))
        }
    }

    func drawMarkers(in context: CGContext) {
        context.saveGState()
        context.scaleBy(x: scale, y: scale)
        for placed in markers { placed.marker.draw(at: placed.start, in: context) }
        context.restoreGState()
    }

    /// The checklist line whose box is under a point of the text view, with the space around it.
    func checkBox(at view: CGPoint) -> Int? {
        let p = CGPoint(x: view.x / scale, y: view.y / scale)
        return markers.first { placed in
            guard placed.marker.isBox else { return false }
            let box = placed.marker.box(at: placed.start)
            return (box.minX - box.width...placed.start.x + placed.marker.width).contains(p.x)
                && abs(p.y - box.midY) <= box.height
        }?.line
    }

    /// Top and height of the line a character is on, or of the last line after all of them.
    func line(at offset: Int) -> (top: Double, height: Double) {
        layout.ensureLayout(for: container)
        let box =
            offset < storage.length
            ? layout.lineFragmentUsedRect(
                forGlyphAt: layout.glyphIndexForCharacter(at: offset), effectiveRange: nil)
            : layout.extraLineFragmentRect
        return (box.minY, box.height)
    }

    // MARK: From the keyboard to the board

    /// A text view's selection after a change, as the board counts it.
    func typed(caret: Int) { session.edited(storage.string, caret: caret) }

    func selected(_ range: NSRange) {
        guard range.location != NSNotFound else { return }
        session.select(range.location..<NSMaxRange(range), in: storage.string)
    }
}
