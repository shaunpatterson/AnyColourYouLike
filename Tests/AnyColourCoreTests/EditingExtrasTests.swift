import Foundation
import Testing

@testable import AnyColourCore

private func box(_ x: Double, _ y: Double, _ w: Double = 100, _ h: Double = 50) -> Item {
    Item(content: .shape(Shape(kind: .rightTriangle, frame: Rect(x: x, y: y, width: w, height: h))))
}

private func controller(_ items: [Item]) -> CanvasController {
    let c = CanvasController(editor: Editor(board: Board(title: "T", items: items)))
    c.snapsToItems = false
    return c
}

private func drag(_ c: CanvasController, _ from: Point, _ to: Point) {
    c.pointerDown(at: from, time: 0)
    c.pointerMoved(to: to, time: 0.1)
    c.pointerUp(at: to, time: 0.2)
}

@Suite struct HandleTests {
    @Test func aSideHandleChangesOneDimensionOnly() {
        let c = controller([box(0, 0)])
        c.editor.selectAll()
        drag(c, Point(x: 100, y: 25), Point(x: 180, y: 90))
        #expect(c.editor.board.items[0].frame == Rect(x: 0, y: 0, width: 180, height: 50))
    }

    @Test func aConstrainedCornerKeepsTheAspect() {
        let c = controller([box(0, 0)])
        c.editor.selectAll()
        c.constrains = true
        drag(c, Point(x: 100, y: 50), Point(x: 300, y: 60))
        #expect(c.editor.board.items[0].frame == Rect(x: 0, y: 0, width: 300, height: 150))
    }

    @Test func aTurnedItemResizesAlongItsOwnAxesAndKeepsTheFarSideStill() {
        var item = box(0, 0)
        item.rotation = .pi / 2
        let c = controller([item])
        c.editor.selectAll()
        let leftBefore = c.position(of: .left) ?? .zero
        let right = c.position(of: .right) ?? .zero
        // The right side of a quarter-turned box faces down.
        drag(c, right, Point(x: right.x, y: right.y + 40))
        let after = c.editor.board.items[0].frame
        #expect(abs(after.width - 140) < 0.001 && abs(after.height - 50) < 0.001)
        #expect((c.position(of: .left) ?? .zero).distance(to: leftBefore) < 0.001)
    }

    @Test func constrainedDragsKeepToOneAxisAndTo45Degrees() {
        let c = controller([box(0, 0)])
        c.constrains = true
        drag(c, Point(x: 20, y: 40), Point(x: 90, y: 55))
        #expect(c.editor.board.items[0].frame == Rect(x: 70, y: 0, width: 100, height: 50))
        c.tool = .connector(arrow: false)
        drag(c, Point(x: 300, y: 300), Point(x: 400, y: 310))
        guard case .connector(let line) = c.editor.board.items[1].content else { return }
        #expect(abs(line.end.point.y - 300) < 0.001)
    }

    @Test func theLassoSelectsOnlyWhatItSurrounds() {
        let items = [box(0, 0), box(300, 0), box(0, 300)]
        let c = controller(items)
        c.tool = .lasso
        c.pointerDown(at: Point(x: -20, y: -20), time: 0)
        for p in [Point(x: 200, y: -20), Point(x: -20, y: 250)] { c.pointerMoved(to: p, time: 0.1) }
        #expect(c.editor.selection == [items[0].id])
        c.pointerUp(at: Point(x: -20, y: 250), time: 0.2)
        #expect(c.lassoPath.isEmpty)
    }

    @Test func theLaserLeavesNothingBehind() {
        let c = controller([])
        c.tool = .laser
        c.pointerDown(at: .zero, time: 0)
        c.pointerMoved(to: Point(x: 50, y: 50), time: 0.1)
        #expect(c.laserTrail.count == 2)
        c.pointerUp(at: Point(x: 50, y: 50), time: 0.2)
        #expect(c.laserTrail.isEmpty && c.editor.board.items.isEmpty && !c.editor.canUndo)
    }

    @Test func rememberedStylesDressNewItemsButNotTheirText() {
        let c = controller([])
        c.styles.remember(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 9, height: 9), text: "old", color: .green)))
        c.tool = .sticky
        drag(c, Point(x: 100, y: 100), Point(x: 100, y: 100))
        guard case .sticky(let note) = c.editor.board.items[0].content else { return }
        #expect(note.color == .green && note.text.isEmpty && note.frame.width == 200)
    }
}

@Suite struct ItemExtrasTests {
    @Test func flippingTwiceRestoresTheBoard() {
        let ink = Stroke(
            inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
            points: [(0.0, 0.0), (30.0, 10.0)].map { p in
                StrokePoint(
                    x: p.0, y: p.1, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0,
                    altitude: 1, secondaryScale: 1, threshold: 0)
            })
        let e = Editor(board: Board(title: "F", items: [box(200, 0), Item(content: .ink([ink]))]))
        e.selectAll()
        let before = e.board
        e.flip(.horizontal)
        // The shape was right of the ink; now it is left of it.
        #expect(e.board.items[0].frame.minX < e.board.items[1].frame.minX)
        guard case .shape(let shape) = e.board.items[0].content else { return }
        #expect(shape.flipHorizontal == true)
        e.flip(.horizontal)
        #expect(e.board == before)
    }

    @Test func stepwiseOrderMovesPastOneItem() {
        let items = [box(0, 0), box(1, 1), box(2, 2)]
        let e = Editor(board: Board(title: "Z", items: items))
        e.selection = [items[0].id]
        e.bringForward()
        #expect(e.board.items.map(\.id) == [items[1].id, items[0].id, items[2].id])
        e.sendBackward()
        #expect(e.board.items.map(\.id) == items.map(\.id))
    }

    @Test func votesCommentsLinksAndFind() {
        let e = Editor(board: Board(title: "N", items: [box(0, 0)]))
        e.selectAll()
        e.vote(1)
        e.vote(1)
        e.vote(-5)
        #expect(e.board.items[0].meta.votes == nil)
        e.vote(2)
        e.setComment("  check the budget ", of: e.board.items[0].id)
        #expect(e.find("BUDGET").count == 1 && e.find("absent").isEmpty)
        #expect(e.setLink("example.com/a") && e.board.items[0].meta.link == "https://example.com/a")
        #expect(!e.setLink("file:///etc/passwd") && !e.setLink("javascript:alert(1)"))
        #expect(e.board.items[0].meta.link == "https://example.com/a")
        e.clearVotes()
        #expect(e.board.items[0].meta.votes == nil)
    }

    @Test func croppingKeepsThePictureUnstretched() {
        let picture = Picture(frame: Rect(x: 0, y: 0, width: 400, height: 200), asset: "a")
        let e = Editor(board: Board(title: "C", items: [Item(content: .picture(picture))]))
        let id = e.board.items[0].id
        e.crop(id, to: Rect(x: 0.25, y: 0, width: 0.5, height: 1))
        #expect(e.board.items[0].frame == Rect(x: 0, y: 0, width: 200, height: 200))
        e.crop(id, to: Rect(x: 0, y: 0, width: 1, height: 1))
        #expect(e.board.items[0].frame == picture.frame)
    }

    @Test func newItemsJoinTheActiveLayerAndRemovingItKeepsThem() {
        let e = Editor(board: Board(title: "L"))
        let layer = e.addLayer(named: "Ideas")
        e.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 10, height: 10))))
        #expect(e.board.items[0].meta.layer == layer)
        e.setLayer(layer, locked: true)
        #expect(e.selection.isEmpty)
        e.removeLayer(layer)
        #expect(e.board.items.count == 1 && e.board.items[0].meta.layer == nil && e.activeLayer == nil)
    }
}

@Suite struct StyleExtrasTests {
    @Test func stylingReachesOnlyTheKindItBelongsTo() {
        let line = Connector(start: .init(point: .zero), end: .init(point: Point(x: 90, y: 0)))
        let picture = Picture(frame: Rect(x: 0, y: 0, width: 10, height: 10), asset: "a")
        let e = Editor(
            board: Board(
                title: "S",
                items: [box(0, 0), Item(content: .connector(line)), Item(content: .picture(picture))]))
        e.selectAll()
        e.setShapeStyle { $0.shadow = true }
        e.setLineStyle { $0.dash = .dashed }
        e.setPicture { $0.mask = .ellipse }
        e.setOpacity(0.01)
        guard case .shape(let shape) = e.board.items[0].content,
            case .connector(let styled) = e.board.items[1].content,
            case .picture(let masked) = e.board.items[2].content
        else { return }
        #expect(shape.shadow == true && styled.dash == .dashed && masked.mask == .ellipse)
        // Never fully invisible, and full opacity is not stored.
        #expect(e.board.items.allSatisfy { $0.meta.opacity == 0.1 })
        e.setOpacity(1)
        #expect(e.board.items.allSatisfy { $0.meta.opacity == nil })
    }

    @Test func layersRenameHideAndTakeTheSelection() {
        let e = Editor(board: Board(title: "L", items: [box(0, 0)]))
        let layer = e.addLayer(named: "A")
        e.renameLayer(layer, to: "B")
        e.selectAll()
        e.moveSelection(toLayer: layer)
        #expect(e.board.layers.map(\.name) == ["B"] && e.board.items[0].meta.layer == layer)
        e.setLayer(layer, hidden: true)
        #expect(e.board.visibleItems.isEmpty && e.selection.isEmpty && e.find("x").isEmpty)
        e.undo()
        #expect(e.board.visibleItems.count == 1)
    }

    @Test func eachKindRemembersItsOwnDefault() {
        var styles = InsertStyles()
        let frame = Rect(x: 0, y: 0, width: 10, height: 10)
        var shape = Shape(kind: .star, frame: frame, fill: .green, text: "secret")
        shape.flipHorizontal = true
        var line = Connector(start: .init(point: .zero), end: .init(point: .zero), color: .red)
        (line.dash, line.label) = (.dotted, "old")
        let contents: [Item.Content] = [
            .shape(shape), .text(TextBox(frame: frame, style: TextStyle(size: 40))), .connector(line), .ink([]),
        ]
        var kept: [Bool] = []
        for content in contents { kept.append(styles.remember(content)) }
        #expect(kept == [true, true, true, false])
        let next = styles.shape(.ellipse, frame: frame)
        #expect(next.fill == .green && next.kind == .ellipse && next.text.isEmpty && next.flipHorizontal == nil)
        #expect(styles.text(frame: frame).style.size == 40)
        let drawn = styles.connector(from: .init(point: .zero), to: .init(point: .zero, arrow: true), color: .black)
        #expect(drawn.color == .red && drawn.dash == .dotted && drawn.label == nil && drawn.end.arrow)
    }
}

@Suite struct TableCellTests {
    @Test func doubleClickingACellEditsThatCell() {
        var table = Table(frame: Rect(x: 0, y: 0, width: 300, height: 90), rows: 3, columns: 3)
        table.header = true
        let c = controller([Item(content: .table(table))])
        c.doubleClick(at: Point(x: 250, y: 75))
        #expect(c.editingCell == 8 && c.editingItem != nil)
        c.doubleClick(at: Point(x: 110, y: 35))
        #expect(c.editingCell == 4)
    }
}

@Test func aNoteOfNegativeWidthStillGetsAnotherBesideIt() {
    let note = Sticky(frame: Rect(x: 20, y: 0, width: -20, height: 90))
    let c = CanvasController(editor: Editor(board: Board(title: "n", items: [Item(content: .sticky(note))])))
    c.addNote(beside: note)
    #expect(c.editor.board.items.count == 2)
}

@Suite struct AttachmentTests {
    private func ends(_ route: Connector.Route, to target: Rect) -> (Point, Point)? {
        let root = Item(content: .shape(Shape(kind: .ellipse, frame: Rect(x: 0, y: 100, width: 100, height: 60))))
        let child = Item(content: .shape(Shape(kind: .rectangle, frame: target)))
        let line = Connector(
            start: .init(item: root.id, point: .zero), end: .init(item: child.id, point: .zero), route: route)
        let e = Editor(board: Board(title: "a", items: [root, child]))
        e.insert(.connector(line))
        guard case .connector(let placed) = e.board.items[2].content else { return nil }
        return (placed.start.point, placed.end.point)
    }

    @Test(arguments: [Connector.Route.curved, .elbow])
    func bentLinesBetweenItemsSideBySideJoinAtTheSides(route: Connector.Route) throws {
        let right = try #require(ends(route, to: Rect(x: 200, y: 0, width: 100, height: 40)))
        #expect(right == (Point(x: 100, y: 130), Point(x: 200, y: 20)))
        let left = try #require(ends(route, to: Rect(x: -300, y: 300, width: 100, height: 40)))
        #expect(left == (Point(x: 0, y: 130), Point(x: -200, y: 320)))
    }

    @Test func stackedItemsAndStraightLinesStillJoinWhereTheCentresPoint() throws {
        let below = try #require(ends(.curved, to: Rect(x: 0, y: 300, width: 100, height: 40)))
        #expect(below == (Point(x: 50, y: 160), Point(x: 50, y: 300)))
        let straight = try #require(ends(.straight, to: Rect(x: 200, y: 110, width: 100, height: 40)))
        #expect(straight == (Point(x: 100, y: 130), Point(x: 200, y: 130)))
    }

    /// Only a file can say so. Each line would follow the other, and move again with every change to the board.
    @Test func linesSaidToHoldOnToEachOtherLetGoAndStayPut() {
        let ids = [UUID(), UUID(), UUID()]
        let items = ids.enumerated().map { i, id in
            let line = Connector(
                start: .init(item: ids[(i + 1) % 3], point: Point(x: Double(i) * 90, y: 0)),
                end: .init(point: Point(x: 40, y: Double(i) * 70)))
            return Item(id: id, content: .connector(line))
        }
        let e = Editor(board: Board(title: "a", items: items))
        e.rename("b")
        let settled = e.board.items
        #expect(settled.map(\.frame) == items.map(\.frame))
        e.rename("c")
        #expect(e.board.items == settled)
    }
}
