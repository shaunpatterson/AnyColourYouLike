import Foundation

/// What a node of a knowledge map is, whatever it looks like.
public enum NodeKind: String, CaseIterable, Sendable {
    case main, item, detail, faded

    /// The kind of what is drawn out of a node of this kind, as long as the map does not show another habit.
    var next: Self { self == .main ? .item : self }
}

/// What a line of a knowledge map is.
public enum LineKind: String, CaseIterable, Sendable {
    case solid, dashed, strong
    /// As thick as `strong`, in the other color of the theme.
    case accent
}

/// Makes an item part of a knowledge map. The kind stays when the theme changes, and both are kept as they were
/// written, so that those of a newer version survive this one.
public struct MapPart: Codable, Equatable, Sendable {
    public var theme: String
    public var kind: String

    init(_ theme: MapTheme, _ kind: NodeKind) { (self.theme, self.kind) = (theme.id, kind.rawValue) }
    init(_ theme: MapTheme, _ kind: LineKind) { (self.theme, self.kind) = (theme.id, kind.rawValue) }

    /// A kind that is not known here looks like the most usual one.
    public var node: NodeKind { NodeKind(rawValue: kind) ?? .item }
    public var line: LineKind { LineKind(rawValue: kind) ?? .solid }
    public var look: MapTheme { MapTheme.named(theme) ?? .earth }
}

/// How a whole knowledge map looks.
public struct MapTheme: Equatable, Sendable, Identifiable {
    public struct Node: Equatable, Sendable {
        public let fill: RGBA
        public let edge: RGBA?
        public let edgeWidth: Double
        /// Across, for words that fit in it.
        let size: Double
        let text: TextStyle
    }

    public struct Line: Equatable, Sendable {
        public let color: RGBA
        public let width: Double
        let dash: LineDash?

        init(_ color: RGBA, _ width: Double, _ dash: LineDash?) {
            (self.color, self.width, self.dash) = (color, width, dash)
        }
    }

    public let id: String
    public let name: String
    private let nodes: [NodeKind: Node]
    private let lines: [LineKind: Line]

    private init(_ id: String, _ name: String, _ nodes: [NodeKind: Node], _ lines: [LineKind: Line]) {
        (self.id, self.name, self.nodes, self.lines) = (id, name, nodes, lines)
    }

    public static func == (a: Self, b: Self) -> Bool { a.id == b.id }

    public func node(_ kind: NodeKind) -> Node {
        nodes[kind] ?? Self.disc(.white, edge: Self.ink, 2, size: 120)
    }

    public func line(_ kind: LineKind) -> Line { lines[kind] ?? Line(Self.ink, 2, nil) }

    public static func named(_ id: String) -> Self? { all.first { $0.id == id } }

    // MARK: The themes

    public static let all = [earth, sketch, candy, plain, midnight]

    /// Dark enough for words, and not so dark that it turns white in Dark Mode, where fills stay as they are.
    static let ink = RGBA(r: 0.13, g: 0.13, b: 0.21)

    private static func disc(
        _ fill: RGBA, edge: RGBA?, _ edgeWidth: Double, size: Double, letters: Double = 17, bold: Bool = false,
        ink: RGBA = ink
    ) -> Node {
        Node(
            fill: fill, edge: edge, edgeWidth: edgeWidth, size: size,
            text: TextStyle(size: letters, bold: bold, alignment: .center, color: ink))
    }

    private static func hex(_ value: Int) -> RGBA {
        RGBA(
            r: Double(value >> 16 & 0xFF) / 255, g: Double(value >> 8 & 0xFF) / 255, b: Double(value & 0xFF) / 255)
    }

    private static func lines(
        _ usual: RGBA, dashed: RGBA? = nil, strong: RGBA, accent: RGBA
    ) -> [LineKind: Line] {
        [
            .solid: Line(usual, 1.5, nil), .dashed: Line(dashed ?? usual, 1.5, .dashed),
            .strong: Line(strong, 5, nil), .accent: Line(accent, 5, nil),
        ]
    }

    public static let earth = Self(
        "earth", "Earth",
        [
            .main: disc(hex(0xD7CEC8), edge: hex(0xE8743F), 3.5, size: 160, letters: 22, bold: true),
            .item: disc(hex(0xD9E8D5), edge: hex(0x8FB573), 1.5, size: 120, letters: 18),
            .detail: disc(hex(0xD7CEC8), edge: hex(0x47614F), 1.5, size: 120, letters: 18),
            .faded: disc(hex(0xEFEBE8), edge: hex(0xB9AFA8), 1.5, size: 104, letters: 16, ink: hex(0x5C534D)),
        ], lines(.black, strong: hex(0xE8743F), accent: hex(0x5E8F5A)))

    static let sketch = Self(
        "sketch", "Sketch",
        [
            .main: disc(hex(0xFBFBF7), edge: hex(0xE07A4C), 4, size: 144, letters: 20, bold: true),
            .item: disc(hex(0xFBFBF7), edge: hex(0xE07A4C), 1.5, size: 110, letters: 16),
            .detail: disc(hex(0xFBF0E6), edge: hex(0xE07A4C), 1.5, size: 96, letters: 15),
            .faded: disc(hex(0xD6CEC8), edge: hex(0xE07A4C), 1.5, size: 110, letters: 16, ink: hex(0x3D3733)),
        ], lines(.black, strong: hex(0xEA3323), accent: hex(0x5597F1)))

    static let candy = Self(
        "candy", "Candy",
        [
            .main: disc(hex(0xFFD84D), edge: nil, 0, size: 156, letters: 22, bold: true),
            .item: disc(hex(0xBBD9FF), edge: nil, 0, size: 120),
            .detail: disc(hex(0xFFC9DC), edge: nil, 0, size: 112),
            .faded: disc(hex(0xE7E7EE), edge: nil, 0, size: 100, letters: 16, ink: hex(0x5A5A66)),
        ], lines(hex(0x7A7F94), strong: hex(0xF0568C), accent: hex(0x3D8BF2)))

    static let plain = Self(
        "ink", "Ink",
        [
            .main: disc(hex(0x26263A), edge: hex(0x8A8AA0), 1.5, size: 152, letters: 21, bold: true, ink: .white),
            .item: disc(.white, edge: hex(0x26263A), 2, size: 116),
            .detail: disc(hex(0xECECF1), edge: hex(0x26263A), 1, size: 108, letters: 16),
            .faded: disc(hex(0xF6F6F8), edge: hex(0xB4B4C0), 1, size: 100, letters: 16, ink: hex(0x62626E)),
        ], lines(.black, dashed: hex(0x7C7C8A), strong: .black, accent: hex(0x8A8A98)))

    /// Lines that show on black and on white alike.
    static let midnight = Self(
        "midnight", "Midnight",
        [
            .main: disc(hex(0x4B3FA8), edge: hex(0xB9AEFF), 3, size: 160, letters: 22, bold: true, ink: .white),
            .item: disc(hex(0x1F4E79), edge: hex(0x6FB7F0), 1.5, size: 120, ink: .white),
            .detail: disc(hex(0x1D5B52), edge: hex(0x5FD0B8), 1.5, size: 112, ink: .white),
            .faded: disc(hex(0x3C3F4C), edge: hex(0x7D8296), 1.5, size: 100, letters: 16, ink: hex(0xD9DBE5)),
        ], lines(hex(0x8E97B5), strong: hex(0xF08A5D), accent: hex(0x3FA9F5)))
}

// MARK: Dressing items

extension MapTheme {
    /// Gives an item the look of a kind. What it was made larger or smaller by, it stays.
    func dress(_ item: inout Item, as kind: NodeKind) {
        let look = node(kind)
        let old = item.meta.mapPart.map { $0.look.diameter(for: item.text, $0.node) }
        item.meta.mapPart = MapPart(self, kind)
        item.content.restyleText { style in
            (style.size, style.bold, style.color) = (look.text.size, look.text.bold, look.text.color)
        }
        switch item.content {
        case .shape(var shape):
            (shape.fill, shape.stroke, shape.lineWidth, shape.dash) = (look.fill, look.edge, look.edgeWidth, nil)
            shape.textStyle.alignment = .center
            item.content = .shape(shape)
        case .sticky(var note):
            note.color = look.fill
            item.content = .sticky(note)
        default: break
        }
        guard let old, item.isRound else { return }
        let scale = diameter(for: item.text, kind) / old
        let box = item.frame
        item.frame = box.insetBy(x: box.width * (1 - scale) / 2, y: box.height * (1 - scale) / 2)
    }

    func dress(_ item: inout Item, as kind: LineKind) {
        guard case .connector(var line) = item.content else { return }
        let look = self.line(kind)
        (line.color, line.lineWidth, line.dash) = (look.color, look.width, look.dash)
        item.content = .connector(line)
        item.meta.mapPart = MapPart(self, kind)
    }

    /// A new node with its middle at `center`.
    func makeNode(_ words: String, _ kind: NodeKind, at center: Point, id: UUID) -> Item {
        let (look, size) = (node(kind), diameter(for: words, kind))
        let shape = Shape(
            kind: .ellipse, frame: Rect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size),
            fill: look.fill, stroke: look.edge, lineWidth: look.edgeWidth, text: words, textStyle: look.text)
        var item = Item(id: id, content: .shape(shape))
        item.meta.mapPart = MapPart(self, kind)
        return item
    }

    func makeLine(_ kind: LineKind, from start: Connector.End, to end: Connector.End, id: UUID) -> Item {
        var item = Item(id: id, content: .connector(Connector(start: start, end: end)))
        dress(&item, as: kind)
        return item
    }

    /// How large a circle has to be for the words, or the usual size if that will do.
    func diameter(for words: String, _ kind: NodeKind) -> Double {
        let look = node(kind)
        return WordFit.diameter(for: words, look.text, atLeast: look.size)
    }
}

extension Item {
    /// A circle, or what somebody made of one, which grows with its words.
    var isRound: Bool { if case .shape(let shape) = content { shape.kind == .ellipse } else { false } }
}

extension Rect {
    func insetBy(x dx: Double, y dy: Double) -> Self {
        Self(x: x + dx, y: y + dy, width: width - 2 * dx, height: height - 2 * dy)
    }
}
