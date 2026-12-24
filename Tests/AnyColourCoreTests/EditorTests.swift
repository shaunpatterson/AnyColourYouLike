import AnyColourCore
import Foundation
import Testing

private func box(_ x: Double, _ y: Double, _ width: Double = 100, _ height: Double = 100) -> Item.Content {
    .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: width, height: height)))
}

private func line(_ from: Point, _ to: Point, start: Double = 0) -> Stroke {
    let points = [from, to].map { p in
        StrokePoint(
            x: p.x, y: p.y, timeOffset: start, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    return Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points)
}

private func editor(_ contents: [Item.Content]) -> Editor {
    Editor(board: Board(title: "t", items: contents.map { Item(content: $0) }))
}

struct EditorTests {
    @Test func alignDistributeAndMatchSize() {
        let e = editor([box(0, 0), box(150, 40, 50, 50), box(500, 90)])
        e.selectAll()
        e.align(.top)
        #expect(e.board.items.map(\.frame.y) == [0, 0, 0])
        e.distribute(.horizontal)
        #expect(e.board.items.map(\.frame.x) == [0, 275, 500])
        e.matchSize()
        #expect(e.board.items.allSatisfy { $0.frame.width == 100 && $0.frame.height == 100 })
    }

    /// It would leave the others without a height, and with nothing to take hold of.
    @Test func aLevelLineDoesNotFlattenTheOthersWhenSizesAreMatched() {
        let level = Connector(start: .init(point: .zero), end: .init(point: Point(x: 90, y: 0)))
        let e = editor([box(0, 0), .connector(level)])
        let before = e.board
        e.selectAll()
        e.matchSize()
        #expect(e.board == before)
    }

    @Test func redoInTheMiddleOfADragKeepsBothSteps() {
        let e = editor([box(0, 0)])
        let original = e.board
        e.rename("renamed")
        let renamed = e.board
        e.undo()
        e.beginTransaction()
        e.redo()
        #expect(e.board == renamed)
        e.selectAll()
        e.move(by: Point(x: 5, y: 5))
        e.endTransaction()
        let end = e.board
        while e.canUndo { e.undo() }
        #expect(e.board == original)
        while e.canRedo { e.redo() }
        #expect(e.board == end)
    }

    @Test func lockedItemsCannotBeMovedErasedOrDeleted() {
        let e = editor([box(0, 0), .ink([line(.zero, Point(x: 50, y: 0))])])
        e.selectAll()
        e.setLocked(true)
        let locked = e.board
        e.move(by: Point(x: 10, y: 10))
        e.delete()
        e.erase(at: Point(x: 25, y: 0), radius: 5)
        e.setColor(.red)
        #expect(e.board == locked)
        e.setLocked(false)
        e.delete()
        #expect(e.board.items.isEmpty)
    }

    @Test func groupsSelectTogetherAndPastedCopiesStayConnected() {
        let e = editor([box(0, 0), box(300, 0)])
        let ids = e.board.items.map(\.id)
        e.insert(
            .connector(
                Connector(start: .init(item: ids[0], point: .zero), end: .init(item: ids[1], point: .zero))))
        e.selectAll()
        e.group()
        e.select(ids[0])
        #expect(e.selection.count == 3)
        e.copy()
        e.paste()
        #expect(e.board.items.count == 6)
        let copies = Array(e.board.items.suffix(3))
        guard case .connector(let c) = copies[2].content else {
            Issue.record("expected a connector")
            return
        }
        #expect(c.start.item == copies[0].id && c.end.item == copies[1].id)
        #expect(copies[0].group != nil && copies[0].group != e.board.items[0].group)
    }

    @Test func deletingAConnectedShapeDetachesTheLine() {
        let e = editor([box(0, 0), box(300, 0)])
        let ids = e.board.items.map(\.id)
        let id = e.insert(
            .connector(
                Connector(start: .init(item: ids[0], point: .zero), end: .init(item: ids[1], point: .zero))))
        guard case .connector(let attached) = e.item(id)?.content else { return }
        #expect(attached.start.point == Point(x: 100, y: 50) && attached.end.point == Point(x: 300, y: 50))
        e.selection = [ids[1]]
        e.delete()
        guard case .connector(let loose) = e.item(id)?.content else { return }
        #expect(loose.end.item == nil && loose.end.point == attached.end.point)
    }

    @Test func orderingAndUndoRestoreExactState() {
        let e = editor([box(0, 0), box(10, 10), box(20, 20)])
        let start = e.board
        e.selection = [e.board.items[0].id]
        e.bringToFront()
        #expect(e.board.items.map(\.frame.x) == [10, 20, 0])
        e.sendToBack()
        #expect(e.board == start)
        e.undo()
        e.undo()
        #expect(e.board == start && !e.canUndo)
        e.redo()
        #expect(e.board.items.map(\.frame.x) == [10, 20, 0])
    }

    @Test func movingAndResizingInkChangesOnlyItsTransform() throws {
        let stroke = line(.zero, Point(x: 100, y: 100))
        let e = editor([.ink([stroke])])
        e.selectAll()
        e.move(by: Point(x: 5, y: 7))
        let frame = try #require(e.selectionFrame)
        e.resize(to: Rect(x: frame.x, y: frame.y, width: frame.width * 2, height: frame.height * 2))
        guard case .ink(let moved) = e.board.items[0].content else { return }
        #expect(moved[0].points == stroke.points)
        #expect(moved[0].transform.a == 2 && moved[0].transform.d == 2)
    }

    @Test func nearbyStrokesShareAnItemAndTheEraserRemovesWholeStrokes() {
        let e = editor([])
        e.addStroke(line(.zero, Point(x: 50, y: 0)))
        e.addStroke(line(Point(x: 0, y: 20), Point(x: 50, y: 20)))
        e.addStroke(line(Point(x: 900, y: 900), Point(x: 950, y: 900)))
        #expect(e.board.items.count == 2)
        e.erase(at: Point(x: 25, y: 20), radius: 3)
        guard case .ink(let left) = e.board.items[0].content else { return }
        #expect(left.count == 1)
    }

    @Test func tableResizeKeepsCellText() {
        var table = Table(frame: Rect(x: 0, y: 0, width: 90, height: 90), rows: 2, columns: 2)
        table[1, 1] = "keep"
        table.resize(rows: 3, columns: 3)
        #expect(table[1, 1] == "keep" && table.cells.count == 9)
        table.resize(rows: 1, columns: 1)
        #expect(table.cells == [""])
    }
}

struct CanvasControllerTests {
    private func drag(_ c: CanvasController, _ from: Point, _ to: Point, holding: Double = 0) {
        c.pointerDown(at: from, time: 0)
        for i in 1...10 {
            let t = Double(i) / 10
            c.pointerMoved(to: Point(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t), time: t / 10)
        }
        c.pointerUp(at: to, time: 0.1 + holding)
    }

    @Test func zoomKeepsTheAnchorStillAndDrawingUsesBoardCoordinates() {
        let c = CanvasController(editor: editor([]))
        let anchor = Point(x: 200, y: 100)
        let before = c.viewport.toBoard(anchor)
        c.viewport.zoom(by: 2, at: anchor)
        #expect(c.viewport.toBoard(anchor) == before)
        c.viewport.zoom(by: 1_000, at: anchor)
        #expect(c.viewport.zoom == Viewport.zoomRange.upperBound)
        c.viewport = Viewport(origin: Point(x: 50, y: 50), zoom: 2)
        c.tool = .pen
        drag(c, Point(x: 0, y: 0), Point(x: 100, y: 0))
        #expect(c.editor.board.items.first?.frame.midX == 75)
    }

    @Test func holdingStillSnapsARoughStrokeToAShape() {
        let c = CanvasController(editor: editor([]))
        c.tool = .pen
        drag(c, .zero, Point(x: 200, y: 4), holding: 1)
        guard case .connector = c.editor.board.items.first?.content else {
            Issue.record("expected a straight line")
            return
        }
        drag(c, Point(x: 0, y: 100), Point(x: 200, y: 104))
        guard case .ink = c.editor.board.items.last?.content else {
            Issue.record("without holding it stays ink")
            return
        }
    }

    @Test func snapToGridAndHandleResize() {
        let c = CanvasController(editor: editor([]))
        c.snapsToGrid = true
        c.tool = .shape(.ellipse)
        drag(c, Point(x: 3, y: 4), Point(x: 98, y: 103))
        #expect(c.editor.board.items[0].frame == Rect(x: 0, y: 0, width: 100, height: 100))
        drag(c, Point(x: 100, y: 100), Point(x: 201, y: 158))
        #expect(c.editor.board.items[0].frame == Rect(x: 0, y: 0, width: 200, height: 160))
    }

    @Test func marqueeSelectsAndDragAlignsToNeighbours() {
        let c = CanvasController(editor: editor([box(0, 0), box(300, 200)]))
        drag(c, Point(x: -20, y: -20), Point(x: 120, y: 120))
        #expect(c.editor.selection == [c.editor.board.items[0].id])
        drag(c, Point(x: 50, y: 50), Point(x: 50, y: 247))
        #expect(c.editor.board.items[0].frame.y == 200, "snapped to the neighbour's top edge")
    }
}

struct LibraryTests {
    @Test func deletedBoardsArePurgedAfterThirtyDays() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "lib-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let library = try Library(root: root)
        let old = try await library.create(title: "old")
        _ = try await library.create(title: "kept")
        try await library.delete(old.id)

        let soon = try Library(root: root) { Date().addingTimeInterval(29 * 86_400) }
        #expect(await soon.boards(deleted: true).map(\.title) == ["old"])
        let later = try Library(root: root) { Date().addingTimeInterval(31 * 86_400) }
        #expect(await later.boards(deleted: true).isEmpty)
        #expect(await later.boards().map(\.title) == ["kept"])
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "\(old.id.uuidString).anycolour").path))
    }

    @Test func removingAFolderKeepsItsBoards() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "lib-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let library = try Library(root: root)
        let outer = try await library.createFolder(name: "outer")
        let inner = try await library.createFolder(name: "inner", parent: outer.id)
        _ = try await library.create(title: "b", folder: inner.id)
        try await library.deleteFolder(inner.id)
        #expect(await library.boards().first?.folder == outer.id)
    }
}
