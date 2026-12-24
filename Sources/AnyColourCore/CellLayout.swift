import Foundation

/// Keeps items in their cells after any change to the board.
enum CellLayout {
    private static let margin = 8.0
    /// Positions closer than this are the same. Moving ink rounds, so an exact test would never settle.
    private static let slack = 1e-6

    static func arrange(_ board: inout Board) {
        // Looked at in place: an item is large, and handing each one over takes four times as long.
        guard board.items.indices.contains(where: { board.items[$0].meta.cell != nil }) else { return }
        release(&board)
        raise(&board)
        var contents: [UUID: [CellAnchor: [Int]]] = [:]
        for (i, item) in board.items.enumerated() {
            if let cell = item.meta.cell { contents[cell.table, default: [:]][cell, default: []].append(i) }
        }
        for i in board.items.indices {
            guard let cells = contents[board.items[i].id] else { continue }
            grow(&board, table: i, around: cells)
            for (cell, items) in cells { place(items, in: cell, ofTable: i, on: &board) }
        }
    }

    /// Lets go of items whose cell no longer exists.
    private static func release(_ board: inout Board) {
        let tables = Dictionary(
            board.items.compactMap { item -> (UUID, Table)? in
                if case .table(let table) = item.content { (item.id, table) } else { nil }
            }
        ) { first, _ in first }
        for i in board.items.indices {
            guard let cell = board.items[i].meta.cell else { continue }
            let table = tables[cell.table]
            let exists =
                (0..<(table?.rows ?? 0)).contains(cell.row) && (0..<(table?.columns ?? 0)).contains(cell.column)
            if !exists || !board.items[i].fitsInCell { board.items[i].meta.cell = nil }
        }
    }

    /// A table is opaque, so what it holds must be in front of it and on the same layer.
    private static func raise(_ board: inout Board) {
        var seen: [UUID: UUID?] = [:]
        var hidden: [UUID: [Item]] = [:]
        for i in board.items.indices {
            let item = board.items[i]
            seen[item.id] = .some(item.meta.layer)
            if let cell = item.meta.cell, seen[cell.table] == nil { hidden[cell.table, default: []].append(item) }
        }
        if !hidden.isEmpty {
            let ids = Set(hidden.values.joined().map(\.id))
            board.items = board.items.filter { !ids.contains($0.id) }.flatMap { [$0] + (hidden[$0.id] ?? []) }
        }
        for i in board.items.indices {
            if let cell = board.items[i].meta.cell, let layer = seen[cell.table] { board.items[i].meta.layer = layer }
        }
    }

    private static func grow(_ board: inout Board, table: Int, around cells: [CellAnchor: [Int]]) {
        let items = board.items
        board.items[table].reshape { table in
            // In a fixed order, so that every device ends up with the same sizes.
            for (cell, contents) in cells.sorted(by: { ($0.key.row, $0.key.column) < ($1.key.row, $1.key.column) }) {
                let boxes = contents.map { items[$0].bounds }
                let width = (boxes.map(\.width).max() ?? 0) + 2 * margin
                table.grow(row: cell.row, column: cell.column, width: width, height: 0)
                let height = text(in: cell, of: table) + stackHeight(boxes) + 2 * margin
                table.grow(row: cell.row, column: cell.column, width: 0, height: height)
            }
        }
    }

    private static func stackHeight(_ boxes: [Rect]) -> Double {
        boxes.reduce(0) { $0 + $1.height } + margin * Double(boxes.count - 1)
    }

    /// Items go below the cell's own text.
    private static func text(in cell: CellAnchor, of table: Table) -> Double {
        let index = cell.row * table.columns + cell.column
        return Table.textHeight(
            table.cells[index], table.textStyle(ofCell: index), width: TableGrid(table).widths[cell.column])
    }

    /// Stacks the items in the middle of the cell.
    private static func place(_ items: [Int], in cell: CellAnchor, ofTable index: Int, on board: inout Board) {
        let holder = board.items[index]
        guard case .table(let table) = holder.content else { return }
        let box = TableGrid(table).frame(row: cell.row, column: cell.column)
        let top = text(in: cell, of: table)
        let boxes = items.map { board.items[$0].bounds }
        var y = box.y + top + (box.height - top - stackHeight(boxes)) / 2
        for (i, own) in zip(items, boxes) {
            let centre = Point(x: box.midX, y: y + own.height / 2)
                .rotated(by: holder.rotation, around: table.frame.center)
            y += own.height + margin
            guard centre.distance(to: own.center) > slack else { continue }
            board.items[i].frame = board.items[i].frame.offsetBy(centre - own.center)
        }
    }
}
