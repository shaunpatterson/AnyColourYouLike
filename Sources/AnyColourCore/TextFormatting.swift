import Foundation

/// How some characters differ from the style of the text around them. `nil` leaves a setting alone.
public struct TextFormat: Codable, Equatable, Sendable {
    /// Bounds for what arrives in other people's files.
    private static let sizes = 1.0...1_000.0
    private static let fontNameLimit = 200
    static let linkLimit = 2_048

    public var size: Double?
    public var bold: Bool?
    public var italic: Bool?
    public var underline: Bool?
    public var strikethrough: Bool?
    public var color: RGBA?
    /// A clear colour takes away the highlight of the text around it.
    public var highlight: RGBA?
    /// A font family name. An empty one is the system font.
    public var font: String?
    /// A web address.
    public var link: String?

    public init(link: String? = nil) { self.link = link }

    /// What has to be said about text to make it look like `style` where the rest looks like `base`.
    init(_ style: TextStyle, over base: TextStyle, link: String?) {
        func change<T: Equatable>(_ new: T, _ old: T) -> T? { new == old ? nil : new }
        size = change(style.size, base.size)
        bold = change(style.bold, base.bold)
        italic = change(style.italic, base.italic)
        underline = change(style.underline == true, base.underline == true)
        strikethrough = change(style.strikethrough == true, base.strikethrough == true)
        color = change(style.color, base.color)
        highlight = change(style.highlight ?? .clear, base.highlight ?? .clear)
        font = change(style.font ?? "", base.font ?? "")
        self.link = link
    }

    /// The whole style of text with this format, inside text of style `base`.
    public func style(over base: TextStyle) -> TextStyle {
        var style = base
        if let size, size.isFinite { style.size = min(max(size, Self.sizes.lowerBound), Self.sizes.upperBound) }
        style.bold = bold ?? base.bold
        style.italic = italic ?? base.italic
        if let underline { style.underline = underline ? true : nil }
        if let strikethrough { style.strikethrough = strikethrough ? true : nil }
        style.color = color ?? base.color
        if let highlight { style.highlight = highlight.a > 0 ? highlight : nil }
        if let font, font.utf8.count <= Self.fontNameLimit { style.font = font.isEmpty ? nil : font }
        return style
    }

    /// The same format, saying only what makes a difference inside `base`.
    func reduced(over base: TextStyle) -> Self {
        let address = link.flatMap { $0.isEmpty || $0.utf8.count > Self.linkLimit ? nil : $0 }
        return Self(style(over: base), over: base, link: address)
    }
}

private extension RGBA {
    static let clear = Self(r: 0, g: 0, b: 0, a: 0)
}

/// Some characters that look different from the rest. Counted in UTF-16 units, as Apple's text systems do.
public struct TextRun: Codable, Equatable, Sendable {
    public var start: Int
    public var length: Int
    public var format: TextFormat

    public init(start: Int, length: Int, format: TextFormat) {
        (self.start, self.length, self.format) = (start, length, format)
    }
}

/// What one line of text, up to its line break, adds to the item's style.
public struct TextLine: Codable, Equatable, Sendable {
    /// Checklists are not in `TextStyle.List`, because older copies of the app could not open a board with one.
    public enum List: String, Codable, Sendable, CaseIterable {
        case plain, bullet, numbered, checklist

        public init(_ list: TextStyle.List) {
            self =
                switch list {
                case .plain: .plain
                case .bullet: .bullet
                case .numbered: .numbered
                }
        }

        /// The same kind for a whole item, which has no checklists of its own.
        public var style: TextStyle.List? { TextStyle.List(rawValue: rawValue) }
    }

    public static let deepest = 8

    /// `nil` follows the item's style.
    public var list: List?
    /// How far in the line starts.
    public var indent: Int?
    public var checked: Bool?
    /// When a checklist line has to be done by. Older copies of the app pass over it.
    public var due: DueDate?

    public init(list: List? = nil, indent: Int? = nil, checked: Bool? = nil, due: DueDate? = nil) {
        (self.list, self.indent, self.checked, self.due) = (list, indent, checked, due)
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        list = try values.decodeIfPresent(List.self, forKey: .list)
        indent = try values.decodeIfPresent(Int.self, forKey: .indent)
        checked = try values.decodeIfPresent(Bool.self, forKey: .checked)
        // A date that makes no sense is no reason to lose the box.
        due = try? values.decodeIfPresent(DueDate.self, forKey: .due)
    }

    public var level: Int { min(max(indent ?? 0, 0), Self.deepest) }
}

/// Formatting stored beside an item's plain text, which older copies of the app and other formats go on using.
///
/// It may come from a stranger, or from a newer version: anything in it that makes no sense is left out rather than
/// making the board unreadable, and `RichText` ignores whatever does not fit the text.
public struct TextFormatting: Codable, Equatable, Sendable {
    private static let countLimit = 20_000

    public internal(set) var runs: [TextRun]
    /// One for each line of the text; missing ones are ordinary.
    public internal(set) var lines: [TextLine]

    public init(runs: [TextRun] = [], lines: [TextLine] = []) {
        (self.runs, self.lines) = (runs, lines)
    }

    public init(from decoder: any Decoder) {
        let values = try? decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys) -> [T?] {
            let list = try? values?.decodeIfPresent([Lenient<T>].self, forKey: key)
            return (list ?? []).prefix(Self.countLimit).map(\.value)
        }
        runs = (read(.runs) as [TextRun?]).compactMap(\.self)
        lines = (read(.lines) as [TextLine?]).map { $0 ?? TextLine() }
    }

    var isEmpty: Bool { runs.isEmpty && lines.isEmpty }

    /// Follows a change of the text made by something that knows nothing of formatting.
    func following(_ old: String, to new: String, style: TextStyle) -> Self? {
        guard !new.isEmpty else { return nil }
        var rich = RichText(old, style: style, formatting: self)
        rich.setText(new)
        return rich.formatting
    }
}

private struct Lenient<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) { value = try? Value(from: decoder) }
}
