import Foundation
import Testing

@testable import AnyColourCore

@Suite struct TableLayoutTests {
    @Test func aPointFindsItsCellWhateverTheSizes() {
        var table = Table(frame: tableBox(10, 10, 200, 120), rows: 3, columns: 2)
        table.setWidth(150, ofColumn: 0)
        table.setHeight(80, ofRow: 1)
        #expect(table.frame == tableBox(10, 10, 250, 160))
        #expect(table.cell(at: Point(x: 155, y: 60)) == 2)
        #expect(table.cell(at: Point(x: 165, y: 60)) == 3)
        #expect(table.cell(at: Point(x: -50, y: 900)) == 4, "outside counts as the nearest cell")
        // Dragging the whole table bigger keeps the proportions.
        table.frame.width = 500
        #expect(TableGrid(table).widths == [300, 200])
        table.evenOut()
        #expect(TableGrid(table).widths == [250, 250])
    }

    @Test(arguments: [[1, 2, 3], [0, 1], [-1, 2], [.infinity, 1], [1e308, 1e308]] as [[Double]])
    func sizesThatMakeNoSenseAreIgnored(_ widths: [Double]) {
        var table = Table(frame: tableBox(0, 0, 200, 40), rows: 1, columns: 2)
        (table.columnWidths, table.cellStyles) = (widths, [CellStyle(fill: .red)])
        #expect(TableGrid(table).widths == [100, 100])
        #expect(table.fill(ofCell: 0) == nil && table.fill(ofCell: 99) == nil)
    }

    @Test func tablesSavedByEarlierVersionsStillOpen() throws {
        let color = #"{"r":0,"g":0,"b":0,"a":1}"#
        let style =
            #"{"size":17,"bold":false,"italic":false,"alignment":"leading","list":"plain","color":"# + color + "}"
        let old =
            #"{"frame":{"x":0,"y":0,"width":90,"height":30},"rows":1,"columns":2,"cells":["a","b"],"textStyle":"#
            + style + #","lineColor":"# + color + #","header":true}"#
        let table = try JSONDecoder().decode(Table.self, from: Data(old.utf8))
        #expect(table.cells == ["a", "b"] && TableGrid(table).widths == [45, 45])
        #expect(table.textStyle(ofCell: 0).bold && table.fill(ofCell: 0) != nil)
        let meta = try JSONDecoder().decode(ItemMeta.self, from: Data("{}".utf8))
        #expect(meta.cell == nil)
    }

    @Test func stylesFollowTheirCellsWhenRowsComeAndGo() {
        let f = TableFixture()
        f.editor.updateTable(f.table) { table in
            table.cells = ["a", "b", "c", "d", "e", "f"]
            table.restyle(table.indices(.row, around: 2)) { $0.fill = .green }
            table.restyleText([5]) { $0.italic = true }
        }
        f.editor.insertRow(at: 0, in: f.table)
        f.editor.insertColumn(at: 1, in: f.table)
        #expect(f.grid.cells == ["", "", "", "a", "", "b", "c", "", "d", "e", "", "f"])
        #expect(f.grid.cells.indices.filter { f.grid.fill(ofCell: $0) == .green } == [6, 8])
        #expect(f.grid.cells.indices.filter { f.grid.textStyle(ofCell: $0).italic } == [11])
        #expect(f.grid.frame.width == 300 && f.grid.frame.height == 160, "the other cells keep their sizes")
        f.editor.removeRow(2, from: f.table)
        #expect(f.grid.cells == ["", "", "", "a", "", "b", "e", "", "f"])
        #expect(f.grid.cells.indices.allSatisfy { f.grid.fill(ofCell: $0) == nil })
        f.editor.undo()
        #expect(f.grid.rows == 4 && f.grid.fill(ofCell: 6) == .green)
    }

    @Test func theLastRowAndColumnStay() {
        let editor = Editor(board: Board(title: ""))
        let id = editor.insert(.table(Table(frame: tableBox(0, 0, 50, 50), rows: 1, columns: 1)))
        editor.removeRow(0, from: id)
        editor.removeColumn(0, from: id)
        guard case .table(let table) = editor.item(id)?.content else { return }
        #expect(table.rows == 1 && table.columns == 1)
    }

    @Test func aStyleForTheWholeTableReachesCellsWithTheirOwn() {
        let f = TableFixture()
        f.editor.updateTable(f.table) { $0.restyleText([3]) { $0.color = .red } }
        f.editor.selection = [f.table]
        f.editor.setTextStyle { $0.underline = true }
        #expect(f.grid.cells.indices.allSatisfy { f.grid.textStyle(ofCell: $0).underline == true })
        #expect(f.grid.textStyle(ofCell: 3).color == .red && f.grid.textStyle(ofCell: 2).color == .black)
    }

    @Test func aRowGrowsForLongText() {
        let f = TableFixture()
        f.editor.setText("one two three four five six seven eight nine ten", of: f.table, cell: 2)
        let grid = TableGrid(f.grid)
        #expect(grid.heights[1] > 100 && grid.heights[0] == 40 && grid.widths == [100, 100])
        f.editor.setText("tall", of: f.table, cell: 0)
        f.editor.updateTable(f.table) { $0.restyleText([0]) { $0.size = 60 } }
        #expect(TableGrid(f.grid).heights[0] == 166, "and for larger text")
    }

    /// Devices sharing a board each work the sizes out, so another answer here would pull them apart.
    @Test(arguments: [
        ("one two three four five six seven eight nine ten", 100.0, 143.5), ("a\n\nb", 100, 79.75), ("abc", 5, 79.75),
        ("one two three", 1_000, 37.25), ("", 100, 0),
    ])
    func textNeedsTheSameRoomInEveryVersion(text: String, width: Double, height: Double) {
        #expect(abs(Table.textHeight(text, TextStyle(size: 17), width: width) - height) < 1e-9)
    }

    @Test(arguments: [0, -5, .infinity, .nan] as [Double])
    func aSizeThatMakesNoSenseIsNotSet(size: Double) {
        var table = Table(frame: tableBox(0, 0, 200, 120), rows: 3, columns: 2)
        let before = table
        table.setWidth(size, ofColumn: 0)
        table.setHeight(size, ofRow: 0)
        table.setWidth(50, ofColumn: 2)
        table.setHeight(50, ofRow: 3)
        #expect(table == before)
    }

    @Test func aColumnTakenOutTakesItsTextAndWidthWithIt() {
        let f = TableFixture()
        f.editor.updateTable(f.table) { table in
            table.cells = ["a", "b", "c", "d", "e", "f"]
            table.setWidth(60, ofColumn: 0)
        }
        f.editor.removeColumn(0, from: f.table)
        #expect(f.grid.cells == ["b", "d", "f"] && f.grid.columns == 1 && f.grid.frame.width == 100)
    }

    /// A stranger's file may ask for letters larger than any board, and a row as high could not be read again.
    @Test func enormousLettersDoNotMakeATableThatCannotBeOpened() throws {
        var table = Table(
            frame: Rect(x: 0, y: 0, width: 300, height: 100), rows: 2, columns: 2, textStyle: TextStyle(size: 9e9))
        table.cells = ["one", "two", "three", "four"]
        let editor = Editor(board: Board(title: "t"))
        let id = editor.insert(.table(table))
        editor.setText("five", of: id, cell: 0)
        #expect(BoardStore.isBounded(try JSONEncoder().encode(editor.board.items.map(\.content))))
    }
}
