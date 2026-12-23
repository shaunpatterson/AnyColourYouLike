import Foundation

public struct Point: Codable, Equatable, Sendable {
    public var x, y: Double

    public init(x: Double, y: Double) {
        (self.x, self.y) = (x, y)
    }

    public static let zero = Self(x: 0, y: 0)

    public static func + (lhs: Self, rhs: Self) -> Self { Self(x: lhs.x + rhs.x, y: lhs.y + rhs.y) }
    public static func - (lhs: Self, rhs: Self) -> Self { Self(x: lhs.x - rhs.x, y: lhs.y - rhs.y) }

    public func distance(to other: Self) -> Double { hypot(x - other.x, y - other.y) }
}

public enum PathElement: Codable, Equatable, Sendable {
    case move(x: Double, y: Double)
    case line(x: Double, y: Double)
    case quad(cx: Double, cy: Double, x: Double, y: Double)
    // A cubic Bézier is three points.
    // swiftlint:disable:next enum_case_associated_values_count
    case cubic(c1x: Double, c1y: Double, c2x: Double, c2y: Double, x: Double, y: Double)
    case close

    /// Every number in the element, x and y alternating.
    public var coordinates: [Double] {
        switch self {
        case .move(let x, let y), .line(let x, let y): [x, y]
        case .quad(let cx, let cy, let x, let y): [cx, cy, x, y]
        case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y): [c1x, c1y, c2x, c2y, x, y]
        case .close: []
        }
    }
}

/// How a line is drawn.
public enum LineDash: String, Codable, Sendable, CaseIterable { case solid, dashed, dotted }

public struct TextStyle: Codable, Equatable, Sendable {
    public enum Alignment: String, Codable, Sendable, CaseIterable { case leading, center, trailing }
    public enum List: String, Codable, Sendable, CaseIterable { case plain, bullet, numbered }

    public var size: Double
    public var bold: Bool
    public var italic: Bool
    public var alignment: Alignment
    public var list: List
    public var color: RGBA
    /// A font family name; `nil` is the system font.
    public var font: String?
    public var underline: Bool?

    public init(
        size: Double = 17, bold: Bool = false, italic: Bool = false, alignment: Alignment = .leading,
        list: List = .plain, color: RGBA = .black, font: String? = nil, underline: Bool? = nil
    ) {
        (self.size, self.bold, self.italic) = (size, bold, italic)
        (self.alignment, self.list, self.color) = (alignment, list, color)
        (self.font, self.underline) = (font, underline)
    }
}

public struct Shape: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case rectangle, roundedRectangle, ellipse, triangle, rightTriangle, diamond, pentagon, hexagon, octagon
        case star, arrowRight, arrowLeft, doubleArrow, speechBubble, heart, plus, parallelogram, trapezoid
        /// An outline stored in `path`, in unit coordinates of `frame`.
        case custom
    }

    public var kind: Kind
    public var frame: Rect
    public var fill: RGBA?
    public var stroke: RGBA?
    public var lineWidth: Double
    public var text: String
    public var textStyle: TextStyle
    public var path: [PathElement]?
    public var dash: LineDash?
    public var shadow: Bool?
    public var flipHorizontal: Bool?
    public var flipVertical: Bool?

    public init(
        kind: Kind, frame: Rect, fill: RGBA? = .blue, stroke: RGBA? = nil, lineWidth: Double = 2,
        text: String = "", textStyle: TextStyle = TextStyle(alignment: .center), path: [PathElement]? = nil
    ) {
        (self.kind, self.frame, self.fill, self.stroke) = (kind, frame, fill, stroke)
        (self.lineWidth, self.text, self.textStyle, self.path) = (lineWidth, text, textStyle, path)
    }
}

public struct Sticky: Codable, Equatable, Sendable {
    public var frame: Rect
    public var text: String
    public var color: RGBA
    public var textStyle: TextStyle

    public init(frame: Rect, text: String = "", color: RGBA = .yellow, textStyle: TextStyle = TextStyle()) {
        (self.frame, self.text, self.color, self.textStyle) = (frame, text, color, textStyle)
    }
}

public struct TextBox: Codable, Equatable, Sendable {
    public var frame: Rect
    public var text: String
    public var style: TextStyle

    public init(frame: Rect, text: String = "", style: TextStyle = TextStyle()) {
        (self.frame, self.text, self.style) = (frame, text, style)
    }
}

public struct Picture: Codable, Equatable, Sendable {
    public var frame: Rect
    /// Content hash of the bytes in the board package.
    public var asset: String
    /// Visible part of the source, in unit coordinates.
    public var crop: Rect
    public var flipHorizontal: Bool?
    public var flipVertical: Bool?
    /// Clips the picture to a shape.
    public var mask: Shape.Kind?

    public init(frame: Rect, asset: String, crop: Rect = Rect(x: 0, y: 0, width: 1, height: 1)) {
        (self.frame, self.asset, self.crop) = (frame, asset, crop)
    }
}

/// A line or arrow, optionally attached to items at either end.
public struct Connector: Codable, Equatable, Sendable {
    public struct End: Codable, Equatable, Sendable {
        public var item: UUID?
        /// Used when not attached, and kept current while attached.
        public var point: Point
        public var arrow: Bool

        public init(item: UUID? = nil, point: Point, arrow: Bool = false) {
            (self.item, self.point, self.arrow) = (item, point, arrow)
        }
    }

    public enum Route: String, Codable, Sendable, CaseIterable { case straight, elbow, curved }

    public var start: End
    public var end: End
    public var route: Route
    public var color: RGBA
    public var lineWidth: Double
    public var dash: LineDash?
    /// Text shown at the middle of the line.
    public var label: String?

    public init(start: End, end: End, route: Route = .straight, color: RGBA = .black, lineWidth: Double = 2) {
        (self.start, self.end, self.route) = (start, end, route)
        (self.color, self.lineWidth) = (color, lineWidth)
    }
}

public struct Table: Codable, Equatable, Sendable {
    public var frame: Rect
    public var rows: Int
    public var columns: Int
    /// Row-major, `rows * columns` long.
    public var cells: [String]
    public var textStyle: TextStyle
    public var lineColor: RGBA
    /// Shades the first row and draws it bold.
    public var header: Bool?

    public init(
        frame: Rect, rows: Int, columns: Int, textStyle: TextStyle = TextStyle(), lineColor: RGBA = .gray
    ) {
        (self.frame, self.rows, self.columns) = (frame, rows, columns)
        (self.cells, self.textStyle, self.lineColor) =
            (Array(repeating: "", count: rows * columns), textStyle, lineColor)
    }

    /// Index into `cells` of the cell under a point of the table's frame.
    public func cell(at p: Point) -> Int {
        let column = min(columns - 1, max(0, Int((p.x - frame.x) / frame.width * Double(columns))))
        let row = min(rows - 1, max(0, Int((p.y - frame.y) / frame.height * Double(rows))))
        return row * columns + column
    }

    public subscript(row: Int, column: Int) -> String {
        get { cells[row * columns + column] }
        set { cells[row * columns + column] = newValue }
    }

    /// Adds or removes rows and columns, keeping the text of cells that remain.
    public mutating func resize(rows newRows: Int, columns newColumns: Int) {
        var next = Array(repeating: "", count: newRows * newColumns)
        for row in 0..<min(rows, newRows) {
            for column in 0..<min(columns, newColumns) { next[row * newColumns + column] = self[row, column] }
        }
        (rows, columns, cells) = (newRows, newColumns, next)
    }
}

public struct LinkCard: Codable, Equatable, Sendable {
    public var frame: Rect
    public var url: String
    public var title: String

    public init(frame: Rect, url: String, title: String) {
        (self.frame, self.url, self.title) = (frame, url, title)
    }
}

/// Any other file kept inside the board.
public struct FileCard: Codable, Equatable, Sendable {
    public var frame: Rect
    /// Content hash of the bytes in the board package.
    public var asset: String
    public var name: String

    public init(frame: Rect, asset: String, name: String) {
        (self.frame, self.asset, self.name) = (frame, asset, name)
    }
}

/// A link to another board in the library.
public struct BoardCard: Codable, Equatable, Sendable {
    public var frame: Rect
    public var board: UUID
    public var title: String

    public init(frame: Rect, board: UUID, title: String) {
        (self.frame, self.board, self.title) = (frame, board, title)
    }
}
