import Foundation

extension Item {
    /// Changes a table so that its top left corner stays put, turned or not.
    mutating func reshape(_ body: (inout Table) -> Void) {
        guard case .table(var table) = content else { return }
        let old = table.frame
        body(&table)
        if rotation != 0 {
            let growth = Point(x: (table.frame.width - old.width) / 2, y: (table.frame.height - old.height) / 2)
            let centre = old.center + growth.rotated(by: rotation, around: .zero)
            (table.frame.x, table.frame.y) = (centre.x - table.frame.width / 2, centre.y - table.frame.height / 2)
        }
        content = .table(table)
    }

    /// Tables cannot nest, a frame may hold a table but not the reverse, and a line's ends already belong to what
    /// they point at.
    var fitsInCell: Bool {
        switch content {
        case .table, .connector: false
        case .shape(let shape) where shape.container == true: false
        default: group == nil
        }
    }
}

public extension Editor {
    // MARK: Items in cells

    /// The cell under `p` that the selection would go into if it were dropped there.
    func cell(for p: Point) -> CellAnchor? {
        let items = selectedItems
        guard !items.isEmpty, items.allSatisfy({ $0.fitsInCell && board.isEditable($0) }) else { return nil }
        for item in index.positions(near: Rect(p, p)).reversed().map({ board.items[$0] }) {
            guard case .table(let table) = item.content, item.isHit(at: p, tolerance: 0), board.isEditable(item),
                !selection.contains(item.id)
            else { continue }
            // Something laid behind or over the whole table is not meant for one of its cells.
            let covers = items.contains { $0.bounds.union(item.bounds) == $0.bounds }
            let (row, column) = TableGrid(table).position(of: p.rotated(by: -item.rotation, around: item.frame.center))
            return covers ? nil : CellAnchor(table: item.id, row: row, column: column)
        }
        return nil
    }

    /// Puts the selection into a cell, which grows to fit.
    func put(in cell: CellAnchor) {
        updateSelected { item in
            if item.fitsInCell { item.meta.cell = cell }
        }
    }

    /// Takes the selection out of its cells, leaving it where it is.
    func takeOutOfCells() { updateSelected { $0.meta.cell = nil } }

    /// The selection, and whatever is written on selected notes and sits in selected frames and in the cells of
    /// selected tables.
    internal var selectionWithContents: Set<UUID> {
        // Most items hold nothing, and finding out what others hold takes a look at the whole board.
        selectedItems.contains(where: \.canHold)
            ? selection.union(board.contents(of: selection)) : selection.union(writing(on: selection))
    }

    // MARK: Table changes

    func updateTable(_ id: UUID, _ body: (inout Table) -> Void) {
        change { board in
            guard let i = board.items.firstIndex(where: { $0.id == id }), board.isEditable(board.items[i]) else {
                return
            }
            board.items[i].reshape(body)
        }
    }

    /// Adds an empty row so that it becomes row `index`.
    func insertRow(at index: Int, in id: UUID) {
        edit(id) { rows, _ in rows.insert(nil, at: min(index, rows.count)) }
    }

    func insertColumn(at index: Int, in id: UUID) {
        edit(id) { _, columns in columns.insert(nil, at: min(index, columns.count)) }
    }

    /// Items in the row stay on the board. The last row cannot be removed.
    func removeRow(_ index: Int, from id: UUID) { edit(id) { rows, _ in rows.remove(at: index) } }
    func removeColumn(_ index: Int, from id: UUID) { edit(id) { _, columns in columns.remove(at: index) } }

    /// Rearranges the table's old row and column numbers; `nil` is a new one.
    private func edit(_ id: UUID, _ body: (_ rows: inout [Int?], _ columns: inout [Int?]) -> Void) {
        guard let item = item(id), board.isEditable(item), case .table(let table) = item.content else { return }
        var (rows, columns) = ((0..<table.rows).map(Optional.some), (0..<table.columns).map(Optional.some))
        body(&rows, &columns)
        guard !rows.isEmpty, !columns.isEmpty else { return }
        change { board in
            for i in board.items.indices {
                if board.items[i].id == id { board.items[i].reshape { $0.rebuild(rows: rows, columns: columns) } }
                guard let cell = board.items[i].meta.cell, cell.table == id else { continue }
                let (row, column) = (rows.firstIndex(of: cell.row), columns.firstIndex(of: cell.column))
                board.items[i].meta.cell = row.flatMap { row in
                    column.map { CellAnchor(table: id, row: row, column: $0) }
                }
            }
        }
    }
}
