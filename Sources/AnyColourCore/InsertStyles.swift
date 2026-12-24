import Foundation

/// The looks remembered for new items ("set as default"). Geometry and text are never remembered.
public struct InsertStyles: Codable, Equatable, Sendable {
    public var shape: Shape?
    public var sticky: Sticky?
    public var text: TextStyle?
    public var connector: Connector?

    public init() {
        // Every slot starts empty: items get their built-in looks.
    }

    /// Remembers the look of `content`. Returns `false` for kinds that have no default.
    @discardableResult
    public mutating func remember(_ content: Item.Content) -> Bool {
        switch content {
        // Or every new shape would be a frame or a graph.
        case .shape(let v) where v.container == true || v.graph != nil: return false
        case .shape(var v):
            v.text = ""
            shape = v
        case .sticky(var v):
            v.text = ""
            sticky = v
        case .text(let v): text = v.style
        case .connector(let v): connector = v
        case .ink, .picture, .table, .link, .file, .board: return false
        }
        forgetWords()
        return true
    }

    /// What was written on the items these looks came from.
    public mutating func forgetWords() {
        shape?.text = ""
        sticky?.text = ""
        connector?.label = nil
    }

    func shape(_ kind: Shape.Kind, frame: Rect) -> Shape {
        guard var next = shape else { return Shape(kind: kind, frame: frame) }
        (next.kind, next.frame, next.text, next.path) = (kind, frame, "", nil)
        (next.flipHorizontal, next.flipVertical) = (nil, nil)
        return next
    }

    func sticky(frame: Rect) -> Sticky {
        guard var next = sticky else { return Sticky(frame: frame) }
        (next.frame, next.text) = (frame, "")
        return next
    }

    func text(frame: Rect) -> TextBox { TextBox(frame: frame, style: text ?? TextStyle()) }

    /// Longer writing goes into a text box rather than onto a sticky note.
    private static let stickyLimit = 280
    private static let stickyLines = 8

    /// A sticky note or text box with words from elsewhere, at the origin.
    public func writing(_ text: String) -> Item.Content {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if text.count <= Self.stickyLimit, lines.count <= Self.stickyLines {
            var note = sticky(frame: Rect(x: 0, y: 0, width: 200, height: 200))
            note.text = text
            note.frame.height = max(200, Table.textHeight(text, note.textStyle, width: 200))
            return .sticky(note)
        }
        // About 45 characters of body text fit across the box.
        let rows = lines.reduce(0) { $0 + max(1, ($1.count + 44) / 45) }
        let style = self.text ?? TextStyle()
        let frame = Rect(x: 0, y: 0, width: 420, height: Double(rows) * style.size * 1.3 + 16)
        return .text(TextBox(frame: frame, text: text, style: style))
    }

    /// Arrowheads follow the tool that was used; everything else follows the default.
    func connector(from start: Connector.End, to end: Connector.End, color: RGBA) -> Connector {
        guard var next = connector else { return Connector(start: start, end: end, color: color) }
        (next.start, next.end, next.label) = (start, end, nil)
        return next
    }
}
