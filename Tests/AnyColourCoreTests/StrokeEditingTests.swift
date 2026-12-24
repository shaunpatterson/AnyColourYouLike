import Foundation
import Testing

@testable import AnyColourCore

private func line(_ y: Double) -> Stroke { drawn([at(0, y), at(100, y)]) }

private func loop(_ box: Rect) -> [Point] {
    [at(box.minX, box.minY), at(box.maxX, box.minY), at(box.maxX, box.maxY), at(box.minX, box.maxY)]
}

private func strokes(_ item: Item) -> [Stroke] {
    guard case .ink(let strokes) = item.content else { return [] }
    return strokes
}

private func editor(_ items: [Item]) -> Editor { Editor(board: Board(title: "t", items: items)) }

struct StrokeLassoTests {
    private let drawing = Item(
        content: .ink([line(0), line(100), line(200)]), meta: ItemMeta(votes: 2, comment: "note"))
    private let middle = Rect(x: -20, y: 70, width: 140, height: 60)

    private func drag(_ c: CanvasController, _ points: [Point]) {
        c.tool = .lasso
        c.pointerDown(at: points[0], time: 0)
        for p in points.dropFirst() { c.pointerMoved(to: p, time: 0.1) }
    }

    @Test func surroundedStrokesBecomeTheirOwnSelectedDrawingInOneStep() {
        let c = CanvasController(editor: editor([drawing]))
        drag(c, loop(middle))
        #expect(c.editor.board.items == [drawing], "nothing is split while the loop is being drawn")
        c.pointerUp(at: at(-20, 70), time: 0.2)
        let items = c.editor.board.items
        #expect(items.map { strokes($0).count } == [2, 1])
        #expect(strokes(items[1]) == [strokes(drawing)[1]])
        #expect(c.editor.selection == [items[1].id])
        #expect(items[0].id == drawing.id && items[0].meta.comment == "note" && items[1].meta == ItemMeta())
        c.editor.undo()
        #expect(c.editor.board.items == [drawing] && !c.editor.canUndo && c.editor.selection.isEmpty)
    }

    @Test func aWhollySurroundedDrawingIsSelectedUnchanged() {
        let e = editor([drawing])
        e.finishLasso(loop(Rect(x: -20, y: -20, width: 140, height: 240)))
        #expect(e.selection == [drawing.id] && !e.canUndo)
    }

    @Test func aLoopInsideADrawingSurroundsNoneOfIt() {
        let ring = Item(content: .ink([drawn(loop(Rect(x: 0, y: 0, width: 200, height: 200)) + [at(0, 0)])]))
        let e = editor([ring])
        e.finishLasso(loop(Rect(x: 60, y: 60, width: 80, height: 80)))
        #expect(e.selection.isEmpty && !e.canUndo)
    }

    @Test func abandonedEmptyAndTooShortLoopsChangeNothing() {
        let c = CanvasController(editor: editor([drawing]))
        drag(c, loop(middle))
        c.cancelTouch()
        c.pointerUp(at: at(-20, 130), time: 0.2)
        drag(c, loop(Rect(x: 400, y: 400, width: 50, height: 50)))
        c.pointerUp(at: at(400, 400), time: 0.4)
        drag(c, [at(50, 80)])
        c.pointerUp(at: at(50, 120), time: 0.5)
        #expect(c.editor.board.items == [drawing] && !c.editor.canUndo)
        #expect(c.editor.selection.isEmpty && c.lassoPath.isEmpty)
    }

    @Test func lockedAndGroupedDrawingsAreNotSplit() {
        var locked = drawing
        locked.locked = true
        var grouped = drawing
        grouped.id = UUID()
        grouped.group = UUID()
        let e = editor([locked, grouped])
        e.finishLasso(loop(middle))
        #expect(e.board.items == [locked, grouped] && !e.canUndo)
        #expect(e.selection == [grouped.id], "a group goes by its centre, as one object")
    }
}

struct FillTests {
    private let square = [at(0, 0), at(100, 0), at(100, 100), at(0, 100), at(0, 0)]

    private func selected(_ strokes: [Stroke]) -> Editor {
        let e = editor([Item(content: .ink(strokes))])
        e.selectAll()
        return e
    }

    private func shape(_ e: Editor) throws -> AnyColourCore.Shape {
        guard case .shape(let shape) = e.board.items[0].content else { throw CocoaError(.featureUnsupported) }
        return shape
    }

    @Test func aClosedStrokeIsFilledBehindAndRecoloured() throws {
        let e = selected([drawn(square)])
        let drawing = e.board.items[0]
        #expect(e.canFill)
        e.fill(.yellow)
        #expect(e.board.items.count == 2 && e.board.items[1] == drawing && e.selection == [drawing.id])
        let fill = try shape(e)
        #expect(fill.kind == .custom && fill.fill == .yellow && fill.stroke == nil)
        #expect(abs(fill.frame.width - 100) < 5 && abs(fill.frame.height - 100) < 5)
        #expect(e.board.items[0].isHit(at: at(50, 50), tolerance: 0))
        e.fill(.green)
        #expect(try e.board.items.count == 2 && shape(e).fill == .green)
        e.undo()
        e.undo()
        #expect(e.board.items == [drawing])
    }

    @Test func strokesJoinedEndToEndCloseAnAreaWhicheverWayTheyWereDrawn() throws {
        let sides = [
            drawn([at(0, 0), at(100, 0)]), drawn([at(100, 100), at(0, 100)]), drawn([at(100, 3), at(100, 97)]),
            drawn([at(0, 3), at(0, 97)]),
        ]
        let e = selected(sides)
        e.fill(.red)
        let fill = try shape(e)
        #expect(abs(fill.frame.width - 100) < 5 && abs(fill.frame.height - 100) < 5)
        #expect(fill.path?.count { $0 == .close } == 1)
    }

    @Test func tailsPastTheCrossingAreLeftOut() throws {
        let e = selected([drawn([at(-40, 0), at(100, 0), at(100, 100), at(0, 100), at(0, -40)])])
        e.fill(.red)
        let frame = try shape(e).frame
        #expect(abs(frame.minX) < 5 && abs(frame.minY) < 5 && abs(frame.width - 100) < 5)
    }

    @Test(arguments: [
        [at(0, 0), at(200, 0)], [at(0, 0), at(200, 200), at(0, 0)],
        [at(100, 0), at(0, 0), at(0, 100), at(100, 100)], [at(0, 0), at(1e200, 0), at(1e200, 1e200), at(0, 0)],
    ])
    func linesAndOpenOrAbsurdCurvesHaveNothingToFill(vertices: [Point]) {
        let points = vertices.map { p in
            StrokePoint(
                x: p.x, y: p.y, timeOffset: 0, width: 3, height: 3, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                secondaryScale: 1, threshold: 0)
        }
        let e = selected([
            Stroke(inkType: "com.apple.ink.pen", color: .red, createdAt: 0, randomSeed: 1, points: points)
        ])
        #expect(!e.canFill)
        e.fill(.red)
        #expect(e.board.items.count == 1 && !e.canUndo)
    }
}
