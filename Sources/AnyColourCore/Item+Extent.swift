import Foundation

/// How far drawing an item reaches. An item drawn again without its neighbours must not leave their overhang cut off,
/// so these areas may be generous but never too small.
package extension Item {
    /// Everything drawing the item may touch, except its shadow: that has a size on screen, whatever the zoom.
    var extent: Rect {
        var area = turned(unturnedExtent)
        if meta.votes != nil || meta.comment != nil || meta.link != nil {
            area = area.union(bounds.insetBy(-Overhang.badge))
        }
        return area.isFinite ? area : .everywhere
    }

    private var unturnedExtent: Rect {
        let box = Rect(Point(x: frame.minX, y: frame.minY), Point(x: frame.maxX, y: frame.maxY))
        switch content {
        case .ink(let strokes): return strokes.reduce(box) { $0.union($1.reach) }
        case .shape(let shape):
            return shape.outline(box).insetBy(-shape.lineWidth)
                .union(TextRoom(content).spill(from: box, centred: true))
        case .sticky, .text: return TextRoom(content).spill(from: box, centred: false)
        case .table(let table): return table.extent
        case .link(let card): return TextRoom("\(card.title)\n\(card.url)", .card).spill(from: box, centred: false)
        case .file(let card): return TextRoom("📄 \(card.name)", .card).spill(from: box, centred: false)
        case .board(let card): return TextRoom("▦ \(card.title)", .card).spill(from: box, centred: false)
        case .connector(let line): return line.extent(box)
        case .picture: return box.insetBy(-Overhang.edge)
        }
    }

    /// Turns an area about the middle of the frame, as the item itself is.
    private func turned(_ area: Rect) -> Rect {
        guard rotation != 0 else { return area }
        let middle = frame.center
        return [
            Point(x: area.minX, y: area.minY), Point(x: area.maxX, y: area.minY), Point(x: area.maxX, y: area.maxY),
            Point(x: area.minX, y: area.maxY),
        ]
        .map { $0.rotated(by: rotation, around: middle) }
        .reduce(Rect(middle, middle)) { $0.union(Rect($1, $1)) }
    }
}

package extension Rect {
    static let everywhere = Self(x: -1e300, y: -1e300, width: 2e300, height: 2e300)

    var isFinite: Bool { (abs(x) + abs(y) + abs(width) + abs(height)).isFinite }
}

private enum Overhang {
    /// Half a card's border, and what smoothing adds.
    static let edge = 2.0
    /// Votes, comment and link markers sit on the corners, and a long number is taller than its disc.
    static let badge = 48.0
    static let arrow = 12.0
    static let labelHeight = 32.0
}

private extension TextStyle {
    static let card = Self(size: 14)
    static let label = Self(size: 13)
}

private extension Stroke {
    /// PencilKit's inks reach up to the whole point size either side of the line.
    var reach: Rect {
        let size = points.reduce(0) { max($0, $1.width, $1.height) }
        let t = transform
        return bounds.insetBy(-size * max(abs(t.a) + abs(t.c), abs(t.b) + abs(t.d), 1))
    }
}

private extension Shape {
    /// The box the outline fills: a stored path, or the curve of a heart, can leave the frame.
    func outline(_ box: Rect) -> Rect {
        guard kind == .custom || kind == .heart else { return box }
        let unit = Rect(x: 0, y: 0, width: 1, height: 1)
        // As far on either side of the middle, because the shape may be mirrored.
        let farthest = (path ?? []).flatMap(\.coordinates).reduce(kind == .heart ? 0.8 : 0.5) { max($0, abs($1 - 0.5)) }
        return Rect(
            unit.map(Point(x: 0.5 - farthest, y: 0.5 - farthest), to: box),
            unit.map(Point(x: 0.5 + farthest, y: 0.5 + farthest), to: box))
    }
}

private extension Table {
    var extent: Rect {
        guard rows > 0, columns > 0, cells.count == rows * columns else { return frame }
        let grid = TableGrid(self)
        var area = frame.insetBy(-Overhang.edge)
        for (i, text) in cells.enumerated() where !text.isEmpty {
            let cell = grid.frame(row: i / columns, column: i % columns)
            area = area.union(TextRoom(text, textStyle(ofCell: i)).spill(from: cell, centred: false))
        }
        return area
    }
}

private extension Connector {
    func extent(_ box: Rect) -> Rect {
        let area = box.insetBy(-Overhang.arrow - lineWidth)
        // As wide as any length can be: which one it is depends on the board.
        let words = (label ?? "") + (showsLength == true ? ", 0,000,000,000.00 mm" : "")
        guard !words.isEmpty else { return area }
        if labelBeside == true { return area.union(besideExtent) }
        // The middle of the line, wherever its route goes, is inside its box.
        let half = Double(words.count) * 4 + 12
        let place = Rect(
            Point(x: box.midX - half, y: box.midY - Overhang.labelHeight / 2),
            Point(x: box.midX + half, y: box.midY + Overhang.labelHeight / 2))
        return area.union(TextRoom(words, .label).spill(from: place, centred: true))
    }
}

/// How much height text could need, worked out from its letters without laying it out. Text too tall for its box
/// is drawn past the end of it.
package struct TextRoom {
    /// Drawing puts a break into anything longer, in UTF-16 units.
    package static let longestParagraph = 4_000

    /// The most a letter can be across, as a share of the font size.
    private enum Letter {
        /// Other scripts and emoji come from other fonts.
        static let foreign = 1.4
        /// The bullet or number in front of a line of a list.
        static let list = 1.5
        static let ascii: [Double] = {
            let known = [(" ijltfrI.,:;'!|()/-", 0.4), ("ABCDEFGHJKLNOPQRSTUVXYZ", 0.85), ("mwMW@%&#+=<>~", 1.1)]
            var widths = [Double](repeating: 0.7, count: 128)
            for (group, share) in known {
                for letter in group.utf8 { widths[Int(letter)] = share }
            }
            return widths
        }()
    }

    private static let inset = 8.0
    private static let lineHeight = 1.3
    private static let foreignLineHeight = 2.5
    /// Chosen fonts can be anything, and Zapfino is the tallest of the system's.
    private static let chosenLineHeight = 3.8

    /// How far a line can be moved in, by each level and by the widest marker, as shares of the font size.
    private static let level = 1.5
    private static let marker = 4.0

    /// The widest thing that cannot be broken is a letter, which in a chosen font may be wider than it is tall.
    private static let widestLetter = 2.0
    /// The longest way of writing a date and a time.
    private static let date = 22.0

    private let size: Double
    private var indent = 0.0
    private var width = 0.0
    private var longestWord = 0.0
    private var paragraphs = 1.0
    /// Dates that may be under their lines.
    private var dates = 0.0
    private var letters = 0.0
    private var lineHeight: Double

    /// The words of a note, shape or text box with their formatting, all taken to be as big as the biggest.
    init(_ content: Item.Content) {
        guard let rich = content.richText else {
            self.init("", TextStyle())
            return
        }
        var biggest = rich.style
        if rich.formatting != nil {
            for style in rich.spans.map({ rich.shownStyle($0.format) }) {
                biggest.size = max(biggest.size, style.size)
                biggest.bold = biggest.bold || style.bold
                biggest.font = biggest.font ?? style.font
            }
        }
        self.init(rich.text, biggest)
        let lines = rich.formatting?.lines ?? []
        guard biggest.list != .plain || lines.contains(where: { $0.level > 0 || $0.list != nil }) else { return }
        let deepest = lines.map(\.level).max() ?? 0
        indent = (Double(deepest) * Self.level + Self.marker) * biggest.size
        // A list has its first bullet or box before it has any words.
        letters = max(letters, 1)
        dates = Double(lines.count { $0.due != nil })
    }

    init(_ text: String, _ style: TextStyle) {
        size = style.size
        var word = 0.0
        var plain = true
        // An accent may be written with its letter or after it. To Swift both are the same text, and what is the same
        // has to take the same room, or nobody would notice that it changed.
        let isASCII = text.utf8.allSatisfy { $0 < 0x80 }
        for scalar in (isASCII ? text : text.precomposedStringWithCanonicalMapping).unicodeScalars {
            letters += 1
            let share = scalar.isASCII ? Letter.ascii[Int(scalar.value)] : Letter.foreign
            if !scalar.isASCII { plain = false }
            if scalar == " " {
                word = 0
            } else if scalar.isASCII ? scalar < " " : scalar.properties.isWhitespace {
                (word, paragraphs) = (0, paragraphs + 1)
            }
            word += share
            width += share
            longestWord = max(longestWord, word)
        }
        if style.list != .plain { width += paragraphs * Letter.list }
        // No letter takes more than four units, however written, and a word may have to go to the next line whole.
        paragraphs += (8 * letters / Double(Self.longestParagraph)).rounded(.down)
        let across = style.size * (style.bold ? 1.1 : 1) * (style.font == nil ? 1 : 1.5)
        width *= across
        longestWord *= across
        let usual = plain ? Self.lineHeight : Self.foreignLineHeight
        lineHeight = style.size * (style.font == nil ? usual : Self.chosenLineHeight)
    }

    /// `box` with room for the text: evenly above and below when centred, and downwards otherwise.
    func spill(from box: Rect, centred: Bool) -> Rect {
        guard letters > 0, box.width > 2 * Self.inset else { return box.insetBy(-Overhang.edge) }
        let available = max(1, box.width - 2 * Self.inset - indent)
        // Every two lines together are wider than the box, or the second would have fitted on the first; and
        // no line is short of the edge by more than the word that did not fit.
        var lines = paragraphs + 2 * width / available
        if longestWord < available { lines = min(lines, paragraphs + width / (available - longestWord)) }
        let height = (min(lines, letters + paragraphs) + dates) * lineHeight
        let middle = box.midY
        let text =
            centred
            ? Rect(x: box.x, y: middle - height / 2, width: box.width, height: height)
            : Rect(x: box.x, y: box.y + Self.inset, width: box.width, height: height)
        // Moved in further than the box is wide, or with a single letter too wide for it, a line sticks out sideways.
        let widest = (dates > 0 ? Self.date : Self.widestLetter) * size
        let excess = max(0, 2 * Self.inset + indent + widest - box.width)
        let whole = box.union(text).insetBy(-Overhang.edge)
        return Rect(x: whole.x - excess, y: whole.y, width: whole.width + 2 * excess, height: whole.height)
    }
}
