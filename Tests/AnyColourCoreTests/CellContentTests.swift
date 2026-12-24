import Foundation
import Testing

@testable import AnyColourCore

@Suite struct CellContentTests {
    @Test func aCellGrowsToFitWhatIsPutInIt() {
        let f = TableFixture()
        f.put(f.shape, row: 1, column: 0)
        let grid = TableGrid(f.grid)
        #expect(grid.widths.map { $0.rounded() } == [176, 100])
        #expect(grid.heights.map { $0.rounded() } == [40, 136, 40])
        #expect(isNear(f.frame(f.shape).center, grid.frame(row: 1, column: 0).center))
        #expect(f.frame(f.shape).width == 160, "the item keeps its size")
        f.editor.undo()
        #expect(f.frame(f.table) == tableBox(0, 0, 200, 120) && f.frame(f.shape).x == 500)
    }

    @Test func aTableFromAFileWithNextToNoWidthGrowsOnlyOnce() {
        let f = TableFixture()
        f.editor.updateTable(f.table) { table in
            (table.frame.width, table.columnWidths) = (5e-324, [79, 1_921])
        }
        f.put(f.shape, row: 1, column: 1)
        let board = f.editor.board
        f.editor.change { _ in }
        #expect(f.editor.board == board)
    }

    @Test func itemsStackBelowTheCellsText() {
        let f = TableFixture()
        let note = f.editor.insert(.sticky(Sticky(frame: tableBox(0, 900, 50, 50))))
        f.editor.setText("Heading", of: f.table, cell: 0)
        f.put(f.shape, row: 0, column: 0)
        f.put(note, row: 0, column: 0)
        let cell = TableGrid(f.grid).frame(row: 0, column: 0)
        #expect(f.frame(f.shape).minY > cell.minY + 25)
        #expect(f.frame(note).minY > f.frame(f.shape).maxY && f.frame(note).maxY < cell.maxY)
    }

    @Test func aCellIsAsWideAsItsWidestItemAndSpacesThemEvenly() {
        let f = TableFixture()
        let sizes = [(50.0, 30.0), (160, 40), (90, 50)]
        let items = sizes.map { f.editor.insert(.sticky(Sticky(frame: tableBox(0, 900, $0.0, $0.1)))) }
        for item in items { f.put(item, row: 1, column: 0) }
        let cell = TableGrid(f.grid).frame(row: 1, column: 0)
        #expect(abs(cell.width - 176) < 1e-6 && cell.height == 152)
        #expect(items.map { f.frame($0).minY.rounded() } == [48, 86, 134])
        #expect(items.allSatisfy { abs(f.frame($0).midX - cell.midX) < 1e-6 })
    }

    @Test func anItemTakenOutStaysWhereItIsAndNoLongerFollows() {
        let f = TableFixture()
        f.put(f.shape, row: 1, column: 0)
        let place = f.frame(f.shape)
        f.editor.selection = [f.shape]
        f.editor.takeOutOfCells()
        #expect(f.editor.item(f.shape)?.meta.cell == nil && f.frame(f.shape) == place)
        f.editor.selection = [f.table]
        f.editor.move(by: Point(x: 300, y: 0))
        #expect(f.frame(f.shape) == place)
    }

    @Test func contentsFollowTheTable() {
        let f = TableFixture()
        f.put(f.shape, row: 2, column: 1)
        let before = f.frame(f.shape)
        f.editor.selection = [f.table]
        f.editor.move(by: Point(x: 30, y: -10))
        #expect(isNear(f.frame(f.shape).center, before.center + Point(x: 30, y: -10)))
        f.editor.rotate(by: .pi / 2)
        let table = f.frame(f.table)
        let cell = TableGrid(f.grid).frame(row: 2, column: 1).center.rotated(by: .pi / 2, around: table.center)
        #expect(isNear(f.frame(f.shape).center, cell))
    }

    @Test func aTurnedTableGrowsWithoutMovingItsCorner() throws {
        let f = TableFixture()
        f.editor.selection = [f.table]
        f.editor.rotate(by: 0.5)
        func corner() throws -> Point {
            let item = try #require(f.editor.item(f.table))
            return Point(x: item.frame.minX, y: item.frame.minY).rotated(by: item.rotation, around: item.frame.center)
        }
        let before = try corner()
        f.put(f.shape, row: 0, column: 0)
        #expect(f.frame(f.table).width > 200)
        #expect(isNear(try corner(), before))
    }

    @Test func draggingAnItemAwayTakesItOut() {
        let f = TableFixture()
        f.put(f.shape, row: 0, column: 0)
        f.editor.move(by: .zero)
        #expect(f.editor.item(f.shape)?.meta.cell != nil)
        f.editor.move(by: Point(x: 400, y: 0))
        #expect(f.editor.item(f.shape)?.meta.cell == nil && f.frame(f.shape).x > 400)
        // Moved together with its table it stays in.
        f.put(f.shape, row: 0, column: 0)
        f.editor.selectAll()
        f.editor.move(by: Point(x: 5, y: 5))
        #expect(f.editor.item(f.shape)?.meta.cell != nil)
    }

    @Test func rowsCarryTheirItems() {
        let f = TableFixture()
        f.put(f.shape, row: 1, column: 1)
        f.editor.insertRow(at: 0, in: f.table)
        f.editor.insertColumn(at: 0, in: f.table)
        #expect(f.editor.item(f.shape)?.meta.cell == CellAnchor(table: f.table, row: 2, column: 2))
        f.editor.removeRow(2, from: f.table)
        #expect(f.editor.item(f.shape) != nil && f.editor.item(f.shape)?.meta.cell == nil)
        // Taking rows off the end lets go as well.
        f.put(f.shape, row: 2, column: 0)
        f.editor.updateTable(f.table) { $0.resize(rows: 1, columns: 3) }
        #expect(f.editor.item(f.shape)?.meta.cell == nil)
    }

    @Test func deletingAndCopyingATableIncludeItsContents() throws {
        let f = TableFixture()
        f.put(f.shape, row: 0, column: 0)
        f.editor.selection = [f.table]
        f.editor.duplicate()
        #expect(f.editor.board.items.count == 4)
        let copy = try #require(f.editor.selectedItems.first { $0.meta.cell != nil })
        #expect(copy.meta.cell?.table != f.table, "the copy sits in the copied table")
        f.editor.selection = [f.shape]
        f.editor.duplicate()
        #expect(f.editor.selectedItems.first?.meta.cell == nil, "a copy of the item alone is loose")
        f.editor.selection = [f.table]
        f.editor.delete()
        #expect(f.editor.item(f.shape) == nil && f.editor.board.items.count == 3)
        f.editor.undo()
        #expect(f.editor.item(f.shape)?.meta.cell?.table == f.table)
    }

    @Test func contentsStayInFrontOfTheTableAndOnItsLayer() {
        let editor = Editor(board: Board(title: ""))
        let shape = editor.insert(.shape(Shape(kind: .star, frame: tableBox(400, 0, 20, 20))))
        let table = editor.insert(.table(Table(frame: tableBox(0, 0, 200, 120), rows: 3, columns: 2)))
        let other = editor.insert(.sticky(Sticky(frame: tableBox(400, 400, 20, 20))))
        let layer = editor.addLayer(named: "Notes")
        editor.selection = [shape]
        editor.put(in: CellAnchor(table: table, row: 0, column: 0))
        #expect(editor.board.items.map(\.id) == [table, shape, other])
        editor.selection = [table]
        editor.moveSelection(toLayer: layer)
        #expect(editor.item(shape)?.meta.layer == layer)
        editor.bringToFront()
        #expect(editor.board.items.map(\.id) == [other, table, shape])
    }

    @Test func inkInACellSettles() {
        let f = TableFixture()
        let ink = f.editor.insert(.ink([pen([Point(x: 700.1, y: 3.3), Point(x: 731.7, y: 29.9)])]))
        f.put(ink, row: 0, column: 1)
        let settled = f.editor.board
        for _ in 0..<20 { f.editor.integrate(settled) }
        f.editor.setBackground(.red)
        #expect(f.editor.item(ink) == settled.items.first { $0.id == ink }, "nothing creeps")
        #expect(f.frame(f.table) == settled.items.first { $0.id == f.table }?.frame)
    }

    @Test func anchorsFromAStrangersFileCannotDoHarm() {
        let id = UUID()
        func anchored(_ item: UUID, _ content: Item.Content, _ row: Int, _ column: Int, in table: UUID) -> Item {
            let cell = CellAnchor(table: table, row: row, column: column)
            return Item(
                id: item, content: content,
                meta: {
                    var m = ItemMeta(); m.cell = cell; return m
                }())
        }
        let table = Item.Content.table(Table(frame: tableBox(0, 0, 100, 100), rows: 2, columns: 2))
        let shape = Item.Content.shape(Shape(kind: .star, frame: tableBox(300, 300, 10, 10)))
        let items = [
            anchored(id, table, 0, 0, in: id),
            anchored(UUID(), shape, -1, 0, in: id),
            anchored(UUID(), shape, .max, .max, in: id),
            anchored(UUID(), shape, 0, 0, in: UUID()),
        ]
        let editor = Editor(board: Board(title: ""))
        editor.integrate(Board(title: "", items: items))
        #expect(editor.board.items.count == 4)
        #expect(editor.board.items.allSatisfy { $0.meta.cell == nil })
        #expect(editor.board.items[1].frame == tableBox(300, 300, 10, 10))
    }
}

@Suite struct CellDropTests {
    private func drag(_ c: CanvasController, from a: Point, to b: Point) {
        c.pointerDown(at: a, time: 0)
        c.pointerMoved(to: Point(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), time: 0.1)
        c.pointerMoved(to: b, time: 0.2)
        c.pointerUp(at: b, time: 0.3)
    }

    @Test func droppingOnACellPutsTheItemThereAsOneUndoStep() {
        let f = TableFixture()
        let c = CanvasController(editor: f.editor)
        let before = f.editor.board
        c.pointerDown(at: Point(x: 580, y: 560), time: 0)
        c.pointerMoved(to: Point(x: 150, y: 60), time: 0.1)
        #expect(c.dropCell == CellAnchor(table: f.table, row: 1, column: 1), "the cell is shown before letting go")
        c.pointerUp(at: Point(x: 150, y: 60), time: 0.2)
        #expect(c.dropCell == nil)
        #expect(f.editor.item(f.shape)?.meta.cell == CellAnchor(table: f.table, row: 1, column: 1))
        f.editor.undo()
        #expect(f.editor.board == before)
    }

    @Test func aTapPicksTheCellAndMovesNothing() {
        let f = TableFixture()
        let c = CanvasController(editor: f.editor)
        f.put(f.shape, row: 0, column: 0)
        let before = f.editor.board
        let target = TableGrid(f.grid).frame(row: 2, column: 1).center
        drag(c, from: target, to: target)
        #expect(f.editor.selection == [f.table] && c.editingCell == 5)
        #expect(f.editor.board == before)
    }

    @Test func thingsThatDoNotBelongInACellAreJustMoved() {
        // A panel bigger than the table, dragged so the pointer ends up over it.
        let f = TableFixture(shape: tableBox(500, 0, 700, 700))
        let c = CanvasController(editor: f.editor)
        drag(c, from: Point(x: 900, y: 300), to: Point(x: 100, y: 60))
        #expect(f.editor.item(f.shape)?.meta.cell == nil)

        let locked = TableFixture()
        locked.editor.selection = [locked.table]
        locked.editor.setLocked(true)
        let other = CanvasController(editor: locked.editor)
        drag(other, from: Point(x: 580, y: 560), to: Point(x: 150, y: 60))
        #expect(locked.editor.item(locked.shape)?.meta.cell == nil && locked.frame(locked.table).width == 200)

        let grouped = TableFixture()
        let mate = grouped.editor.insert(.sticky(Sticky(frame: tableBox(900, 900, 10, 10))))
        grouped.editor.selection = [grouped.shape, mate]
        grouped.editor.group()
        drag(CanvasController(editor: grouped.editor), from: Point(x: 580, y: 560), to: Point(x: 150, y: 60))
        #expect(grouped.editor.item(grouped.shape)?.meta.cell == nil)
    }
}
