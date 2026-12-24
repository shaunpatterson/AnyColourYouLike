import AnyColourCore
import Foundation

extension EditingSteps {
    /// What can be done to tables, and to items in their cells.
    static let tables: [Step] = [
        ("insert table", { $0.insert(.table($1.table())) }),
        ("put in cell", { editor, choices in choices.cell(on: editor.board).map(editor.put) }),
        ("take out of cells", { editor, _ in editor.takeOutOfCells() }),
        (
            "insert row",
            { editor, choices in
                choices.cell(on: editor.board).map { editor.insertRow(at: $0.row, in: $0.table) }
            }
        ),
        (
            "insert column",
            { editor, choices in
                choices.cell(on: editor.board).map { editor.insertColumn(at: $0.column + 1, in: $0.table) }
            }
        ),
        (
            "remove row",
            { editor, choices in
                choices.cell(on: editor.board).map { editor.removeRow($0.row, from: $0.table) }
            }
        ),
        (
            "remove column",
            { editor, choices in
                choices.cell(on: editor.board).map { editor.removeColumn($0.column, from: $0.table) }
            }
        ),
        (
            "resize table",
            { editor, choices in
                let (rows, columns) = (choices.below(6), choices.below(6))
                choices.cell(on: editor.board).map {
                    editor.updateTable($0.table) { $0.resize(rows: rows, columns: columns) }
                }
            }
        ),
        (
            "cell sizes",
            { editor, choices in
                let size = choices.number(-10...400)
                choices.cell(on: editor.board).map { cell in
                    editor.updateTable(cell.table) { table in
                        table.setWidth(size, ofColumn: cell.column)
                        table.setHeight(size, ofRow: cell.row)
                    }
                }
            }
        ),
        (
            "even out",
            { editor, choices in
                choices.cell(on: editor.board).map { editor.updateTable($0.table) { $0.evenOut() } }
            }
        ),
    ]
}
