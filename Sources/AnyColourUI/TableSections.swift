import AnyColourCore
import SwiftUI

struct TableSection: View {
    let editor: Editor
    let id: UUID
    let table: AnyColourCore.Table

    /// Past this a table is no longer readable on a board.
    private static let sizes = 1.0...100.0

    var body: some View {
        Section("Table") {
            SharedToggle("Header Row", .one(table.header == true)) { on in
                editor.updateTable(id) { $0.header = on ? true : nil }
            }
            .accessibilityIdentifier("headerRow")
            SharedStepper("Rows", .one(Double(table.rows)), in: Self.sizes, unit: "") { step in
                editor.updateTable(id) { $0.resize(rows: $0.rows + Int(step), columns: $0.columns) }
            }
            .accessibilityIdentifier("tableRows")
            SharedStepper("Columns", .one(Double(table.columns)), in: Self.sizes, unit: "") { step in
                editor.updateTable(id) { $0.resize(rows: $0.rows, columns: $0.columns + Int(step)) }
            }
            .accessibilityIdentifier("tableColumns")
            Button("Make Rows and Columns Even") { editor.updateTable(id) { $0.evenOut() } }
                .accessibilityIdentifier("evenOut")
        }
    }
}

/// The look of the cell last tapped, or of its row or column, and the rows and columns beside it.
struct CellSection: View {
    let model: AppModel
    let controller: CanvasController
    let id: UUID
    let table: AnyColourCore.Table
    @State private var scope = AnyColourCore.Table.Scope.cell

    private static let extent = 20.0...2_000.0
    private static let extentStep = 10.0

    private var editor: Editor { controller.editor }
    private var cell: Int { min(controller.editingCell, table.cells.count - 1) }
    private var row: Int { cell / table.columns }
    private var column: Int { cell % table.columns }
    private var covered: [Int] { table.indices(scope, around: cell) }

    var body: some View {
        Section("Row \(row + 1), Column \(column + 1)") {
            Picker("Apply To", selection: $scope) {
                ForEach([AnyColourCore.Table.Scope.cell, .row, .column], id: \.self) { scope in
                    Text(scope.rawValue.capitalized).tag(scope)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("cellScope")
            ColorSwatches("Cell Color", Shared(covered.map(table.fill(ofCell:)))) { color in
                restyle { $0.fill = color }
            }
            Button("No Cell Color") { restyle { $0.fill = nil } }
                .disabled(covered.allSatisfy { table.style(ofCell: $0).fill == nil })
            text
            size("Column Width", TableGrid(table).widths[column]) { $0.setWidth($1, ofColumn: column) }
                .accessibilityIdentifier("columnWidth")
            size("Row Height", TableGrid(table).heights[row]) { $0.setHeight($1, ofRow: row) }
                .accessibilityIdentifier("rowHeight")
        }
        Section { rowsAndColumns }
    }

    @ViewBuilder private var text: some View {
        let styles = covered.map(table.textStyle(ofCell:))
        TextStyleMenu(model: model, state: Shared(styles)) { style in restyleText { $0 = style } }
        SharedToggle("Bold Text", Shared(styles.map(\.bold))) { on in restyleText { $0.bold = on } }
            .accessibilityIdentifier("cellBold")
        ColorSwatches("Cell Text Color", Shared(styles.map(\.color))) { color in restyleText { $0.color = color } }
        SharedPicker("Cell Alignment", Shared(styles.map(\.alignment)), options: TextStyle.Alignment.allCases) {
            $0.rawValue.capitalized
        } set: { alignment in
            restyleText { $0.alignment = alignment }
        }
    }

    @ViewBuilder private var rowsAndColumns: some View {
        Button("Insert Row Above") { editor.insertRow(at: row, in: id) }
        Button("Insert Row Below") { editor.insertRow(at: row + 1, in: id) }
            .accessibilityIdentifier("insertRowBelow")
        Button("Insert Column Before") { editor.insertColumn(at: column, in: id) }
        Button("Insert Column After") { editor.insertColumn(at: column + 1, in: id) }
        Button("Delete Row", role: .destructive) { editor.removeRow(row, from: id) }.disabled(table.rows == 1)
        Button("Delete Column", role: .destructive) { editor.removeColumn(column, from: id) }
            .disabled(table.columns == 1)
    }

    private func size(
        _ title: String, _ value: Double, set: @escaping (inout AnyColourCore.Table, Double) -> Void
    ) -> some View {
        SharedStepper(title, .one(value.rounded()), in: Self.extent, unit: " pt") { step in
            editor.updateTable(id) { table in
                set(&table, min(Self.extent.upperBound, max(Self.extent.lowerBound, value + step * Self.extentStep)))
            }
        }
    }

    private func restyle(_ body: (inout CellStyle) -> Void) {
        editor.updateTable(id) { $0.restyle(covered, body) }
    }

    private func restyleText(_ body: (inout TextStyle) -> Void) {
        editor.updateTable(id) { $0.restyleText(covered, body) }
    }
}
