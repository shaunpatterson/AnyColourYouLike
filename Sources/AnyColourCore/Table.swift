import Foundation

/// How one cell differs from the rest of its table.
public struct CellStyle: Codable, Equatable, Sendable {
    public var fill: RGBA?
    /// Replaces the table's text style.
    public var text: TextStyle?

    public init(fill: RGBA? = nil, text: TextStyle? = nil) {
        (self.fill, self.text) = (fill, text)
    }
}

/// The table cell an item sits in. The table carries the item along and grows to fit it.
public struct CellAnchor: Codable, Hashable, Sendable {
    public var table: UUID
    public var row: Int
    public var column: Int

    public init(table: UUID, row: Int, column: Int) {
        (self.table, self.row, self.column) = (table, row, column)
    }
}

public struct Table: Codable, Equatable, Sendable {
    /// Which cells a change applies to, starting from one of them.
    public enum Scope: String, CaseIterable, Sendable { case cell, row, column, table }

    private static let headerFill = RGBA(r: 0.9, g: 0.9, b: 0.9)

    public var frame: Rect
    public var rows: Int
    public var columns: Int
    /// Row-major, `rows * columns` long.
    public var cells: [String]
    public var textStyle: TextStyle
    public var lineColor: RGBA
    /// Shades the first row and draws it bold.
    public var header: Bool?
    /// Relative sizes; `nil`, or anything that does not fit the table, means all the same.
    public internal(set) var columnWidths: [Double]?
    public internal(set) var rowHeights: [Double]?
    /// Row-major like `cells`; ignored unless it is as long.
    public internal(set) var cellStyles: [CellStyle]?

    public init(
        frame: Rect, rows: Int, columns: Int, textStyle: TextStyle = TextStyle(), lineColor: RGBA = .gray
    ) {
        (self.frame, self.rows, self.columns) = (frame, rows, columns)
        (self.cells, self.textStyle, self.lineColor) =
            (Array(repeating: "", count: rows * columns), textStyle, lineColor)
    }

    public subscript(row: Int, column: Int) -> String {
        get { cells[row * columns + column] }
        set { cells[row * columns + column] = newValue }
    }

    // MARK: Styles

    /// How the cell differs from the table; empty when it does not.
    public func style(ofCell index: Int) -> CellStyle {
        guard let cellStyles, cellStyles.count == cells.count, cellStyles.indices.contains(index) else {
            return CellStyle()
        }
        return cellStyles[index]
    }

    /// What the cell is filled with, if not the table's plain white.
    public func fill(ofCell index: Int) -> RGBA? {
        let shaded = header == true && index < columns
        return style(ofCell: index).fill ?? (shaded ? Self.headerFill : nil)
    }

    /// The text style the cell is drawn with.
    public func textStyle(ofCell index: Int) -> TextStyle {
        var style = style(ofCell: index).text ?? textStyle
        if header == true, index < columns { style.bold = true }
        return style
    }

    /// The indices of the cells `scope` covers around `cell`.
    public func indices(_ scope: Scope, around cell: Int) -> [Int] {
        guard cells.indices.contains(cell) else { return [] }
        return switch scope {
        case .cell: [cell]
        case .row: cells.indices.filter { $0 / columns == cell / columns }
        case .column: cells.indices.filter { $0 % columns == cell % columns }
        case .table: Array(cells.indices)
        }
    }

    public mutating func restyle(_ indices: [Int], _ body: (inout CellStyle) -> Void) {
        var next = cells.indices.map(style(ofCell:))
        for i in indices where next.indices.contains(i) { body(&next[i]) }
        cellStyles = next.allSatisfy { $0 == CellStyle() } ? nil : next
        fitText()
    }

    /// Changes the text style of some cells, starting from the style each has now.
    public mutating func restyleText(_ indices: [Int], _ body: (inout TextStyle) -> Void) {
        let base = textStyle
        restyle(indices) { cell in
            var text = cell.text ?? base
            body(&text)
            cell.text = text == base ? nil : text
        }
    }

    /// Changes the table's text style, and every cell's own style with it.
    mutating func restyleAllText(_ body: (inout TextStyle) -> Void) {
        body(&textStyle)
        restyle(Array(cells.indices)) { cell in
            guard var text = cell.text else { return }
            body(&text)
            cell.text = text
        }
    }

    // MARK: Rows and columns

    /// Adds or removes rows and columns at the end, keeping the text of cells that remain.
    public mutating func resize(rows newRows: Int, columns newColumns: Int) {
        rebuild(
            rows: (0..<newRows).map { $0 < rows ? $0 : nil },
            columns: (0..<newColumns).map { $0 < columns ? $0 : nil })
    }

    /// Makes a table of the given old rows and columns. `nil` stands for a new, empty one.
    mutating func rebuild(rows nextRows: [Int?], columns nextColumns: [Int?]) {
        guard !nextRows.isEmpty, !nextColumns.isEmpty else { return }
        let grid = TableGrid(self)
        let old = self
        let heights = Self.sizes(nextRows, from: grid.heights)
        let widths = Self.sizes(nextColumns, from: grid.widths)
        let sources = nextRows.flatMap { row in
            nextColumns.map { column in row.flatMap { r in column.map { r * old.columns + $0 } } }
        }
        cells = sources.map { $0.map { old.cells[$0] } ?? "" }
        cellStyles = old.cellStyles == nil ? nil : sources.map { $0.map(old.style(ofCell:)) ?? CellStyle() }
        (rows, columns) = (nextRows.count, nextColumns.count)
        if old.rowHeights != nil { rowHeights = heights }
        if old.columnWidths != nil { columnWidths = widths }
        (frame.width, frame.height) = (widths.reduce(0, +), heights.reduce(0, +))
    }

    /// New rows and columns are as big as the average one.
    private static func sizes(_ sources: [Int?], from old: [Double]) -> [Double] {
        let average = old.reduce(0, +) / Double(old.count)
        return sources.map { $0.map { old[$0] } ?? average }
    }

    // MARK: Sizes

    /// Makes a cell at least this big. Nothing ever shrinks.
    mutating func grow(row: Int, column: Int, width: Double, height: Double) {
        // Below this a difference is rounding, and growing by it would never settle.
        let slack = 1e-6
        let grid = TableGrid(self)
        if width > grid.widths[column] + slack { setWidth(width, ofColumn: column) }
        if height > grid.heights[row] + slack { setHeight(height, ofRow: row) }
    }

    /// The least a column or row is left with when another changes. In a table from a file with next to no width they
    /// would come to nothing, which is taken for damage from then on.
    private static let leastSize = 1.0

    /// The other columns keep their widths, so the table changes size.
    public mutating func setWidth(_ width: Double, ofColumn column: Int) {
        var widths = TableGrid(self).widths.map { max($0, Self.leastSize) }
        guard widths.indices.contains(column), width.isFinite, width > 0 else { return }
        widths[column] = width
        (columnWidths, frame.width) = (widths, widths.reduce(0, +))
    }

    public mutating func setHeight(_ height: Double, ofRow row: Int) {
        var heights = TableGrid(self).heights.map { max($0, Self.leastSize) }
        guard heights.indices.contains(row), height.isFinite, height > 0 else { return }
        heights[row] = height
        (rowHeights, frame.height) = (heights, heights.reduce(0, +))
    }

    /// Makes all rows and all columns the same size.
    public mutating func evenOut() { (rowHeights, columnWidths) = (nil, nil) }

    /// Makes rows tall enough for their text.
    mutating func fitText() {
        for i in cells.indices where !cells[i].isEmpty {
            let width = TableGrid(self).widths[i % columns]
            let height = Self.textHeight(cells[i], textStyle(ofCell: i), width: width)
            grow(row: i / columns, column: i % columns, width: 0, height: height)
        }
    }

    /// Far more than anybody writes in a cell. A file may ask for letters of any size, and a board with a row as high
    /// as the largest of them could not be read again.
    private static let tallestText = 1e6

    /// The room text needs in a cell, margins included. An estimate: every device must get the same answer,
    /// whatever fonts it has.
    static func textHeight(_ text: String, _ style: TextStyle, width: Double) -> Double {
        guard !text.isEmpty else { return 0 }
        let (glyph, line, margin) = (0.55, 1.25, 8.0)
        let perLine = max(1, (width - 2 * margin) / (style.size * glyph))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).reduce(0.0) {
            $0 + max(1, (Double($1.count) / perLine).rounded(.up))
        }
        return min(Self.tallestText, lines * style.size * line + 2 * margin)
    }
}

/// Where a table's rows and columns lie, before the table is turned.
public struct TableGrid: Equatable, Sendable {
    public let widths: [Double]
    public let heights: [Double]
    /// Left edges of the columns and top edges of the rows, ending with the far edge of the last.
    private let xs: [Double]
    private let ys: [Double]

    public init(_ table: Table) {
        widths = Self.sizes(table.columnWidths, count: table.columns, total: table.frame.width)
        heights = Self.sizes(table.rowHeights, count: table.rows, total: table.frame.height)
        xs = widths.reduce(into: [table.frame.x]) { $0.append(($0.last ?? 0) + $1) }
        ys = heights.reduce(into: [table.frame.y]) { $0.append(($0.last ?? 0) + $1) }
    }

    /// Board files can come from anyone, so sizes that make no sense are ignored.
    private static func sizes(_ stored: [Double]?, count: Int, total: Double) -> [Double] {
        let sum = stored?.reduce(0, +) ?? 0
        guard let stored, stored.count == count, sum.isFinite, stored.allSatisfy({ $0 > 0 }) else {
            return Array(repeating: total / Double(count), count: count)
        }
        return stored.map { $0 / sum * total }
    }

    public func frame(row: Int, column: Int) -> Rect {
        Rect(x: xs[column], y: ys[row], width: widths[column], height: heights[row])
    }

    /// The row and column nearest to a point.
    public func position(of p: Point) -> (row: Int, column: Int) {
        (ys.dropFirst().dropLast().count { $0 <= p.y }, xs.dropFirst().dropLast().count { $0 <= p.x })
    }
}

public extension Table {
    /// Index into `cells` of the cell under a point of the table's frame.
    func cell(at p: Point) -> Int {
        let (row, column) = TableGrid(self).position(of: p)
        return row * columns + column
    }
}
