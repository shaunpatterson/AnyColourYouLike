import Foundation

/// The words of a text box, sticky note or shape together with how they look.
///
/// Offsets count UTF-16 units. The formatting always fits the text: no run is empty, overlaps another or splits
/// a character, and nothing is stored that makes no difference.
public struct RichText: Equatable, Sendable {
    /// A stretch of text that looks the same throughout.
    public struct Span: Equatable, Sendable {
        public let range: Range<Int>
        public let format: TextFormat
    }

    static let linkColor = RGBA(r: 0, g: 0.44, b: 0.9)

    public internal(set) var text: String
    public internal(set) var style: TextStyle
    var runs: [TextRun]
    var lines: [TextLine]

    public init(_ text: String, style: TextStyle = TextStyle(), formatting: TextFormatting? = nil) {
        (self.text, self.style) = (text, style)
        (runs, lines) = (formatting?.runs ?? [], formatting?.lines ?? [])
        settle()
    }

    /// What to store beside the plain text; `nil` when that says it all.
    public var formatting: TextFormatting? {
        runs.isEmpty && lines.isEmpty ? nil : TextFormatting(runs: runs, lines: lines)
    }

    public var length: Int { text.utf16.count }

    // MARK: Reading

    /// The whole text, in order, cut where the look changes.
    public var spans: [Span] {
        var found: [Span] = []
        var end = 0
        for run in runs {
            if run.start > end { found.append(Span(range: end..<run.start, format: TextFormat())) }
            end = run.start + run.length
            found.append(Span(range: run.start..<end, format: run.format))
        }
        if end < length || found.isEmpty { found.append(Span(range: end..<length, format: TextFormat())) }
        return found
    }

    /// How text of a format is drawn, which for a link is not only as its style says.
    public func shownStyle(_ format: TextFormat) -> TextStyle {
        var shown = format.style(over: style)
        if format.link != nil {
            shown.underline = true
            if format.color == nil { shown.color = Self.linkColor }
        }
        return shown
    }

    /// The different styles found in part of the text, or at the place between two characters.
    public func styles(in range: Range<Int>) -> [TextStyle] {
        guard !range.isEmpty else { return [inherited(at: range.lowerBound).style(over: style)] }
        return spans.filter { $0.range.overlaps(range) }.map { $0.format.style(over: style) }
    }

    /// Addresses linked to in part of the text, in order.
    public func links(in range: Range<Int>) -> [String] {
        runs.filter { run in
            let own = run.start..<(run.start + run.length)
            return own.overlaps(range) || (range.isEmpty && own.contains(range.lowerBound))
        }
        .compactMap(\.format.link)
    }

    /// Format of the character that starts at or holds `offset`.
    func format(at offset: Int) -> TextFormat {
        runs.first { $0.start <= offset && offset < $0.start + $0.length }?.format ?? TextFormat()
    }

    /// What newly typed text looks like: the same as the character before it, on the same line if there is one.
    func inherited(at offset: Int) -> TextFormat {
        func neighbour(_ index: Int) -> TextFormat? {
            guard (0..<length).contains(index), unit(at: index) != Self.lineBreak else { return nil }
            return self.format(at: index)
        }
        let (before, after) = (neighbour(offset - 1), neighbour(offset))
        var format = before ?? after ?? self.format(at: max(0, offset - 1))
        // Typing goes on inside a link, but not off its end.
        if before?.link != after?.link { format.link = nil }
        return format
    }

    // MARK: Keeping order

    package static let lineBreak = UInt16(UInt8(ascii: "\n"))

    func unit(at offset: Int) -> UInt16 { text.utf16[text.utf16.index(text.startIndex, offsetBy: offset)] }

    /// Moves an offset off the middle of a character to its end, and into the text.
    func boundary(_ offset: Int) -> Int {
        let place = min(max(offset, 0), length)
        let index = text.utf16.index(text.startIndex, offsetBy: place)
        if index == text.endIndex || index.samePosition(in: text) != nil { return place }
        return text.utf16.distance(from: text.startIndex, to: text.index(after: index))
    }

    func aligned(_ range: Range<Int>) -> Range<Int> { boundary(range.lowerBound)..<boundary(range.upperBound) }

    /// Makes the formatting fit the text again.
    mutating func settle() {
        settleRuns()
        settleLines()
    }

    private mutating func settleRuns() {
        guard !runs.isEmpty else { return }
        let size = length
        var settled: [TextRun] = []
        var end = 0
        // Where two runs overlap, the one that starts first has it.
        for (_, run) in runs.enumerated().sorted(by: { ($0.element.start, $0.offset) < ($1.element.start, $1.offset) })
        {
            let from = min(max(run.start, 0), size)
            let start = max(end, boundary(from))
            let stop = boundary(from + min(max(run.length, 0), size - from))
            guard start < stop else { continue }
            end = stop
            let format = run.format.reduced(over: style)
            guard format != TextFormat() else { continue }
            if let last = settled.last, last.start + last.length == start, last.format == format {
                settled[settled.count - 1].length = stop - last.start
            } else {
                settled.append(TextRun(start: start, length: stop - start, format: format))
            }
        }
        runs = settled
    }

    private mutating func settleLines() {
        guard !lines.isEmpty else { return }
        lines = lines.prefix(lineCount).map { line in
            var line = line
            if line.list == TextLine.List(style.list) { line.list = nil }
            line.indent = line.level == 0 ? nil : line.level
            line.checked = line.list == .checklist && line.checked == true ? true : nil
            if line.list != .checklist { line.due = nil }
            return line
        }
        while lines.last == TextLine() { lines.removeLast() }
    }
}

public extension Item.Content {
    /// The words of the kinds of item that can have formatting, and `nil` for the rest. The title
    /// of a frame has one look.
    var richText: RichText? {
        get {
            switch self {
            case .shape(let v) where v.container == true: nil
            case .shape(let v): RichText(v.text, style: v.textStyle, formatting: v.formatting)
            case .sticky(let v): RichText(v.text, style: v.textStyle, formatting: v.formatting)
            case .text(let v): RichText(v.text, style: v.style, formatting: v.formatting)
            case .table, .ink, .picture, .connector, .link, .file, .board: nil
            }
        }
        set {
            guard let new = newValue else { return }
            // The formatting goes last: changing the plain text adjusts it.
            switch self {
            case .shape(var v):
                (v.textStyle, v.text) = (new.style, new.text)
                v.formatting = new.formatting
                self = .shape(v)
            case .sticky(var v):
                (v.textStyle, v.text) = (new.style, new.text)
                v.formatting = new.formatting
                self = .sticky(v)
            case .text(var v):
                (v.style, v.text) = (new.style, new.text)
                v.formatting = new.formatting
                self = .text(v)
            case .table, .ink, .picture, .connector, .link, .file, .board: break
            }
        }
    }

    /// Text in shapes is centred from top to bottom; elsewhere it starts at the top.
    var centresText: Bool { if case .shape = self { true } else { false } }

    internal var formatting: TextFormatting? {
        switch self {
        case .shape(let v): v.formatting
        case .sticky(let v): v.formatting
        case .text(let v): v.formatting
        case .table, .ink, .picture, .connector, .link, .file, .board: nil
        }
    }

    /// Changes the style of all the words. Links and lists stay.
    internal mutating func restyleText(_ body: (inout TextStyle) -> Void) {
        guard var rich = richText else { return }
        rich.restyleAll(body)
        richText = rich
    }
}
