import Foundation

/// A named saved view of part of the board.
public struct BoardScene: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var rect: Rect

    public init(id: UUID = UUID(), name: String, rect: Rect) {
        (self.id, self.name, self.rect) = (id, name, rect)
    }
}

/// A named set of items that can be hidden or locked together. Items with no layer are on the base layer.
public struct Layer: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var hidden: Bool
    public var locked: Bool

    public init(id: UUID = UUID(), name: String, hidden: Bool = false, locked: Bool = false) {
        (self.id, self.name, self.hidden, self.locked) = (id, name, hidden, locked)
    }
}

/// How a white board looks, whatever the system is set to.
public enum BoardAppearance: String, Codable, Sendable, CaseIterable { case light, dark }

/// The pattern drawn on the canvas when the grid is shown.
public enum Paper: String, Codable, Sendable, CaseIterable {
    case dots, lines, grid, isometric, hexagons

    /// A pattern from a newer version is no reason not to open the board.
    public init(from decoder: any Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .dots
    }
}

/// Optional extras any item may carry. Every field is optional so older boards still open.
public struct ItemMeta: Codable, Equatable, Sendable {
    /// 0...1; `nil` is opaque.
    public var opacity: Double?
    /// A web address opened from the item.
    public var link: String?
    public var layer: UUID?
    public var votes: Int?
    public var comment: String?
    /// Hides what is under the item until it is tapped. See `Item.isCover`.
    public var cover: Bool?
    /// The table cell the item sits in.
    public var cell: CellAnchor?
    /// The frame the item sits in, which takes it along, or the sticky note that a drawing is written on.
    public var container: UUID?
    /// The words of a PDF page that it quotes or highlights. Like every field, also read in `init(from:)`.
    public var source: PassageLink?
    /// Says that the picture or video was made smaller.
    public internal(set) var smaller: SmallerCopy?
    /// What it is in a knowledge map, and the theme that gave it its look.
    public internal(set) var mapPart: MapPart?
    /// Which part of a sequence diagram it is.
    public internal(set) var part: SequencePart?

    enum CodingKeys: String, CodingKey {
        case opacity, link, layer, votes, comment, cover, cell, container, source, smaller, part, mapPart
    }

    public init(
        opacity: Double? = nil, link: String? = nil, layer: UUID? = nil, votes: Int? = nil, comment: String? = nil
    ) {
        (self.opacity, self.link, self.layer, self.votes, self.comment) = (opacity, link, layer, votes, comment)
    }
}

/// A board. `items` is ordered back to front: array order is z-order.
public struct Board: Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var items: [Item]
    public var background: RGBA
    public var showsGrid: Bool
    public var scenes: [BoardScene]
    public var layers: [Layer]
    /// `nil` is the dot grid.
    public var paper: Paper?
    /// `nil` follows the system.
    public var appearance: BoardAppearance?
    /// `nil` when nothing on the board stands for a real length.
    public var scale: BoardScale?

    public init(
        id: UUID = UUID(), title: String, items: [Item] = [], background: RGBA = .white,
        showsGrid: Bool = true, scenes: [BoardScene] = [], layers: [Layer] = []
    ) {
        (self.id, self.title, self.items) = (id, title, items)
        (self.background, self.showsGrid, self.scenes, self.layers) = (background, showsGrid, scenes, layers)
    }

    /// Items that are drawn and can be picked: those not on a hidden layer.
    public var visibleItems: [Item] {
        layers.contains(where: \.hidden) ? items.filter(isVisible) : items
    }

    package func isVisible(_ item: Item) -> Bool {
        layers.isEmpty || !layers.contains { $0.hidden && $0.id == item.meta.layer }
    }

    /// Whether the boards differ in nothing but their items.
    func hasSameSettings(as other: Self) -> Bool {
        var (mine, theirs) = (self, other)
        (mine.items, theirs.items) = ([], [])
        return mine == theirs
    }

    /// Whether to draw the board dark. Only a white board ever is; a colour the person chose is left alone.
    public func isDark(inDarkMode systemIsDark: Bool) -> Bool {
        guard background == .white else { return false }
        return appearance.map { $0 == .dark } ?? systemIsDark
    }

    /// Names of the files the board's items refer to.
    public var assets: [String] {
        items.compactMap(\.content.asset)
    }

    /// Whether the item may be changed: neither it nor its layer is locked.
    public func isEditable(_ item: Item) -> Bool {
        !item.locked && !layers.contains { $0.id == item.meta.layer && ($0.locked || $0.hidden) }
    }
}

public struct Item: Equatable, Sendable, Identifiable {
    /// Kept in a box of its own, so that copying a board of thousands of items copies little more than pointers.
    public indirect enum Content: Codable, Equatable, Sendable {
        case ink([Stroke])
        case shape(Shape)
        case sticky(Sticky)
        case text(TextBox)
        case picture(Picture)
        case connector(Connector)
        case table(Table)
        case link(LinkCard)
        case file(FileCard)
        case board(BoardCard)
    }

    public var id: UUID
    public var content: Content
    public var locked: Bool
    public var group: UUID?
    /// Radians clockwise about the centre of `frame`. Ink and lines rotate their points instead.
    public var rotation: Double
    /// Most items have none of it, so it is kept apart and only when there is some. Every item is copied and compared
    /// at each step of a drag, and what is in here is large.
    public var meta: ItemMeta {
        get { rare?.meta ?? ItemMeta() }
        set { rare = newValue == ItemMeta() ? nil : Rare(newValue) }
    }
    private var rare: Rare?
    /// Parts of `meta` that are asked of every item after every change, without copying the rest.
    var container: UUID? { rare?.meta.container }
    var cell: CellAnchor? { rare?.meta.cell }
    var mapPart: MapPart? { rare?.meta.mapPart }

    private final class Rare: Equatable, Sendable {
        let meta: ItemMeta

        init(_ meta: ItemMeta) { self.meta = meta }

        static func == (a: Rare, b: Rare) -> Bool { a === b || a.meta == b.meta }
    }

    public init(
        id: UUID = UUID(), content: Content, locked: Bool = false, group: UUID? = nil, rotation: Double = 0,
        meta: ItemMeta = ItemMeta()
    ) {
        (self.id, self.content, self.locked, self.group, self.rotation) = (id, content, locked, group, rotation)
        self.meta = meta
    }

    public static func == (a: Self, b: Self) -> Bool {
        a.id == b.id && a.locked == b.locked && a.group == b.group && a.rotation == b.rotation && a.rare == b.rare
            && (a.content.isCopy(of: b.content) || a.content == b.content)
    }
}

private extension Item.Content {
    /// Whether both are the same box, as in all the items a change leaves alone. It spares comparing what is inside.
    func isCopy(of other: Self) -> Bool {
        withUnsafeBytes(of: self) { mine in
            withUnsafeBytes(of: other) { theirs in
                guard let a = mine.baseAddress, let b = theirs.baseAddress else { return false }
                return memcmp(a, b, mine.count) == 0
            }
        }
    }
}

/// Extended-range sRGB, so wide-gamut colours survive (components may fall outside 0...1).
public struct RGBA: Codable, Hashable, Sendable {
    public var r, g, b, a: Double

    public init(r: Double, g: Double, b: Double, a: Double = 1) {
        (self.r, self.g, self.b, self.a) = (r, g, b, a)
    }

    public static let black = Self(r: 0, g: 0, b: 0)
    public static let white = Self(r: 1, g: 1, b: 1)
    public static let gray = Self(r: 0.6, g: 0.6, b: 0.62)
    public static let red = Self(r: 0.93, g: 0.26, b: 0.21)
    public static let orange = Self(r: 0.98, g: 0.6, b: 0.1)
    public static let yellow = Self(r: 1, g: 0.88, b: 0.35)
    public static let green = Self(r: 0.3, g: 0.73, b: 0.35)
    public static let blue = Self(r: 0.25, g: 0.55, b: 0.96)
    public static let purple = Self(r: 0.61, g: 0.35, b: 0.85)
}

public struct Rect: Codable, Equatable, Sendable {
    public var x, y, width, height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        (self.x, self.y, self.width, self.height) = (x, y, width, height)
    }
}

/// One pen stroke: everything needed to redraw it identically.
public struct Stroke: Codable, Equatable, Sendable {
    public struct Transform: Codable, Equatable, Sendable {
        public var a, b, c, d, tx, ty: Double

        public init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) {
            (self.a, self.b, self.c, self.d, self.tx, self.ty) = (a, b, c, d, tx, ty)
        }

        public static let identity = Self(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)
    }

    /// The region left visible after partial erasing.
    public struct Mask: Codable, Equatable, Sendable {
        public var evenOdd: Bool
        public var elements: [PathElement]

        public init(evenOdd: Bool, elements: [PathElement]) {
            (self.evenOdd, self.elements) = (evenOdd, elements)
        }
    }

    public var inkType: String
    public var color: RGBA
    /// Seconds since 1970.
    public var createdAt: Double
    public var transform: Transform
    public var mask: Mask?
    /// Drives the texture of grainy inks.
    public var randomSeed: UInt32
    public var points: [StrokePoint]
    /// Where the note it is written on was when the stroke was put in its place. See `NoteLayout`.
    public internal(set) var onNote: NotePlace?

    enum CodingKeys: String, CodingKey { case inkType, color, createdAt, transform, mask, randomSeed, points, onNote }

    public init(
        inkType: String, color: RGBA, createdAt: Double, transform: Transform = .identity,
        mask: Mask? = nil, randomSeed: UInt32, points: [StrokePoint]
    ) {
        (self.inkType, self.color, self.createdAt, self.transform) = (inkType, color, createdAt, transform)
        (self.mask, self.randomSeed, self.points) = (mask, randomSeed, points)
    }
}

/// A spline control point. Encoded as a fixed-order number array to keep boards small:
/// `[x, y, timeOffset, width, height, opacity, force, azimuth, altitude, secondaryScale, threshold]`.
public struct StrokePoint: Codable, Equatable, Sendable {
    public var x, y, timeOffset, width, height, opacity, force, azimuth, altitude, secondaryScale, threshold: Double

    public init(
        x: Double, y: Double, timeOffset: Double, width: Double, height: Double, opacity: Double,
        force: Double, azimuth: Double, altitude: Double, secondaryScale: Double, threshold: Double
    ) {
        (self.x, self.y, self.timeOffset, self.width, self.height) = (x, y, timeOffset, width, height)
        (self.opacity, self.force, self.azimuth, self.altitude) = (opacity, force, azimuth, altitude)
        (self.secondaryScale, self.threshold) = (secondaryScale, threshold)
    }

    public init(from decoder: any Decoder) throws {
        var c = try decoder.unkeyedContainer()
        func next() throws -> Double { try c.decode(Double.self) }
        try self.init(
            x: next(), y: next(), timeOffset: next(), width: next(), height: next(), opacity: next(),
            force: next(), azimuth: next(), altitude: next(), secondaryScale: next(), threshold: next())
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.unkeyedContainer()
        for v in [x, y, timeOffset, width, height, opacity, force, azimuth, altitude, secondaryScale, threshold] {
            try c.encode(v)
        }
    }
}
