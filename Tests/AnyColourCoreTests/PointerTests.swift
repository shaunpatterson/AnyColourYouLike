import Foundation
import Testing

@testable import AnyColourCore

private func box(_ x: Double, _ y: Double, _ width: Double = 100, _ height: Double = 100) -> Item {
    Item(content: .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: width, height: height))))
}

private func controller(_ items: [Item] = [], zoom: Double = 1) -> CanvasController {
    let c = CanvasController(editor: Editor(board: Board(title: "t", items: items)))
    c.viewport.zoom = zoom
    return c
}

private extension CanvasController {
    /// Presses at the first of some places on the board, moves through the others and lets go at the last.
    func drag(_ places: Point..., extending: Bool = false) {
        pointerDown(at: viewport.toView(places[0]), time: 0, extending: extending)
        for (i, place) in places.enumerated().dropFirst() {
            pointerMoved(to: viewport.toView(place), time: Double(i) / 10)
        }
        pointerUp(at: viewport.toView(places[places.count - 1]), time: Double(places.count) / 10)
    }

    func line(_ position: Int) -> Connector? {
        if case .connector(let line) = editor.board.items[position].content { line } else { nil }
    }
}

/// Moving, turning and rubbing out what is already there.
struct DraggingTests {
    @Test func aBoxSettlesOnTheNearestLineAndLetsGoOfIt() {
        let c = controller([box(0, 0, 400, 400), box(1_000, 1_000, 10, 10)])
        c.pointerDown(at: at(1_005, 1_005), time: 0)
        // The middle is two points short of the large box's, and the far edges three points past it.
        c.pointerMoved(to: at(198, 198), time: 0.1)
        #expect(c.editor.board.items[1].frame == Rect(x: 195, y: 195, width: 10, height: 10))
        #expect(c.guides.x == 200 && c.guides.y == 200)
        c.pointerMoved(to: at(255, 265), time: 0.2)
        #expect(c.guides.x == nil && c.guides.y == nil)
        c.pointerUp(at: at(255, 265), time: 0.3)
        #expect(c.editor.board.items[1].frame == Rect(x: 250, y: 260, width: 10, height: 10))
    }

    @Test func nearIsMeasuredOnScreen() {
        let c = controller([box(0, 0, 400, 400), box(1_000, 1_000, 10, 10)], zoom: 4)
        c.drag(at(1_005, 1_005), at(208, 698))
        #expect(c.editor.board.items[1].frame.x == 203, "three units are twelve points away")
    }

    @Test func itemsMovedTogetherDoNotStickToEachOther() {
        let c = controller([box(0, 0), box(300, 517)])
        c.editor.selectAll()
        c.drag(at(50, 50), at(53, 54))
        #expect(c.editor.board.items.map(\.frame.x) == [3, 303] && c.editor.board.items.map(\.frame.y) == [4, 521])
    }

    @Test func onAGridItemsMoveFromLineToLine() {
        let c = controller([box(0, 0)])
        c.snapsToGrid = true
        c.drag(at(50, 50), at(63, 48))
        #expect(c.editor.board.items[0].frame == Rect(x: 20, y: 0, width: 100, height: 100))
    }

    @Test func turningFollowsThePointerAndSettlesOnlyNearASixthOfARightAngle() {
        let c = controller([box(100, 100)])
        c.editor.selectAll()
        func place(_ degrees: Double) -> Point {
            at(150, 150) + at(78 * sin(degrees * .pi / 180), -78 * cos(degrees * .pi / 180))
        }
        c.pointerDown(at: place(0), time: 0)
        for (pointer, shown) in [(40.0, 40.0), (80, 80), (91.5, 90), (93, 93), (133.5, 135)] {
            c.pointerMoved(to: place(pointer), time: 0)
            #expect(abs(c.editor.board.items[0].rotation * 180 / .pi - shown) < 1e-6)
        }
        c.pointerUp(at: place(133.5), time: 1)
        c.editor.undo()
        #expect(c.editor.board.items[0].rotation == 0 && !c.editor.canUndo)
    }

    @Test func eitherEndOfALineCanBeDraggedAndTheRestOfTheBoardPicked() {
        let line = Connector(start: .init(point: at(0, 0)), end: .init(point: at(100, 0)))
        let c = controller([Item(content: .connector(line)), box(300, 300)])
        c.editor.select(c.editor.board.items[0].id)
        c.drag(at(0, 0), at(0, 50), at(10, 60))
        #expect(c.line(0)?.start.point == at(10, 60) && c.line(0)?.end.point == at(100, 0))
        c.editor.undo()
        #expect(c.line(0) == line && !c.editor.canUndo)
        c.drag(at(350, 350))
        #expect(c.editor.selection == [c.editor.board.items[1].id])
    }

    @Test func aDragIsOneUndoStepAndNotPartOfTheNext() {
        for (from, to) in [(at(50, 50), at(250, 250)), (at(100, 50), at(150, 50))] {
            let c = controller([box(0, 0)])
            let before = c.editor.board
            c.editor.selectAll()
            c.drag(from, at(120, 120), to)
            let moved = c.editor.board
            c.editor.setOpacity(0.5)
            c.editor.undo()
            #expect(c.editor.board == moved && moved != before)
            c.editor.undo()
            #expect(c.editor.board == before)
        }
    }

    @Test func shiftClicksAddAndTakeAwayAndEmptyCanvasDeselects() {
        let c = controller([box(0, 0), box(200, 0), box(400, 0)])
        let ids = c.editor.board.items.map(\.id)
        c.editor.selection = Set(ids[1...])
        c.editor.group()
        c.drag(at(50, 50))
        c.drag(at(250, 50), extending: true)
        #expect(c.editor.selection == Set(ids), "with the item come those grouped with it")
        c.drag(at(450, 50), extending: true)
        #expect(c.editor.selection == [ids[0]])
        c.drag(at(50, 300))
        #expect(c.editor.selection.isEmpty)
        // A selection box that touches one of a group takes them all.
        c.drag(at(350, 200), at(420, 50))
        #expect(c.editor.selection == Set(ids[1...]))
        c.tool = .sticky
        #expect(c.editor.selection.isEmpty)
    }

    @Test func theEraserTakesWholeStrokesItTouchesOnScreenAsOneStep() {
        let lines = [0.0, 20, 27, 60].map { y in pen([at(0, y), at(100, y)]) }
        let c = controller([Item(content: .ink(lines))], zoom: 4)
        c.tool = .eraser
        // At this zoom it reaches one and a half units past the edge of the ink, which is two wide on each side.
        c.drag(at(50, 0), at(50, 17), at(50, 20))
        #expect(c.editor.board.items.first?.content == .ink(Array(lines[2...])))
        c.drag(at(50, 27), at(50, 60))
        #expect(c.editor.board.items.isEmpty)
        c.editor.undo()
        c.editor.undo()
        #expect(c.editor.board.items.first?.content == .ink(lines) && !c.editor.canUndo)
    }

    @Test(arguments: [
        Tool.select, .hand, .pen, .eraser, .shape(.star), .sticky, .text, .frame, .connector(arrow: true), .lasso,
        .laser, .room,
    ])
    func whatIsShownWhileDraggingGoesWhenItEnds(tool: Tool) {
        let c = controller([box(0, 0)])
        c.tool = tool
        func shown() -> [Bool] {
            [
                c.marquee != nil, c.liveStroke != nil, c.connectorPreview != nil, !c.lassoPath.isEmpty,
                !c.laserTrail.isEmpty,
            ]
        }
        c.pointerDown(at: at(200, 200), time: 0)
        for x in [220.0, 240, 260] { c.pointerMoved(to: at(x, 230), time: 0.1) }
        let position: Int? =
            switch tool {
            case .select, .shape, .sticky, .text, .frame: 0
            case .pen: 1
            case .connector: 2
            case .lasso: 3
            case .laser: 4
            case .hand, .eraser, .room: nil
            }
        #expect(shown() == (0..<5).map { $0 == position })
        #expect(c.marquee == (position == 0 ? Rect(x: 200, y: 200, width: 60, height: 30) : nil))
        c.pointerUp(at: at(260, 230), time: 0.3)
        #expect(!shown().contains(true) && !c.isDragging)
    }

    @Test func aLoopTakenOverByAZoomSelectsNothing() {
        let c = controller([box(0, 0)])
        c.tool = .lasso
        c.drag(at(-10, -10), at(110, -10), at(110, 110), at(-10, 110))
        #expect(!c.editor.selection.isEmpty)
        c.pointerDown(at: at(-10, -10), time: 1)
        #expect(c.editor.selection.isEmpty, "a new loop starts afresh")
        for place in [at(110, -10), at(110, 110), at(-10, 110)] { c.pointerMoved(to: place, time: 1.1) }
        c.cancelTouch()
        #expect(c.editor.selection.isEmpty && c.lassoPath.isEmpty)
    }
}

/// Making new things.
struct CreatingTests {
    /// A press that hardly moves on screen, whatever that is on the board, puts down something of the usual size.
    @Test(arguments: [0.25, 1, 4], [Tool.shape(.star), .sticky, .text])
    func aTapMakesTheUsualSizeAndADragItsOwn(zoom: Double, tool: Tool) {
        let c = controller(zoom: zoom)
        c.tool = tool
        c.drag(at(500, 500), at(500 + 3 / zoom, 500))
        let usual =
            switch tool {
            case .sticky: Rect(x: 400, y: 400, width: 200, height: 200)
            case .text: Rect(x: 500, y: 500, width: 220, height: 44)
            default: Rect(x: 420, y: 440, width: 160, height: 120)
            }
        let made = c.editor.board.items[0]
        #expect(made.frame == usual && c.editor.selection == [made.id] && c.tool == .select)
        // Words are what notes and text are for. Shapes often stay empty.
        #expect(c.editingItem == (tool == .shape(.star) ? nil : made.id))
        c.tool = tool
        c.drag(at(100, 100), at(100 - 5 / zoom, 100 + 9 / zoom))
        #expect(c.editor.board.items[1].frame == Rect(x: 100 - 5 / zoom, y: 100, width: 5 / zoom, height: 9 / zoom))
    }

    @Test func withShiftABoxIsSquareAndALineKeepsToAnEighthOfATurn() throws {
        let c = controller()
        c.constrains = true
        for (to, square) in [
            (at(-30, 50), Rect(x: -50, y: 0, width: 50, height: 50)),
            (at(80, -20), Rect(x: 0, y: -80, width: 80, height: 80)),
        ] {
            c.tool = .shape(.star)
            c.drag(.zero, to)
            #expect(c.editor.board.items.last?.frame == square)
        }
        c.tool = .connector(arrow: true)
        c.drag(at(900, 900), at(950, 852))
        let end = try #require(c.line(2)).end.point - at(900, 900)
        #expect(abs(end.x + end.y) < 1e-9 && end.x > 0)
        #expect(abs(end.distance(to: .zero) - hypot(50, 48)) < 1e-9, "as long as it was drawn")
    }

    @Test(arguments: [0.25, 1, 4])
    func aLineNeedsLengthOnScreenAndTwoDifferentItems(zoom: Double) {
        let c = controller([box(0, 0, 400, 400)], zoom: zoom)
        c.tool = .connector(arrow: true)
        c.drag(at(1_000, 1_000), at(1_000 + 3 / zoom, 1_000))
        #expect(c.editor.board.items.count == 1)
        c.drag(at(100, 100), at(300, 300))
        #expect(c.line(1)?.start.item == c.editor.board.items[0].id && c.line(1)?.end.item == nil)
        #expect(c.editingItem == nil)
        c.tool = .connector(arrow: false)
        c.drag(at(1_000, 1_000), at(1_000 + 5 / zoom, 1_000))
        #expect(c.line(2)?.end.point == at(1_000 + 5 / zoom, 1_000))
    }

    /// Holding still at the end asks for a shape, so slow drawing alone must not, and a shaky hand still must.
    @Test(arguments: [0.5, 1, 2], [false, true])
    func onlyAPauseAtTheEndAsksForAShape(zoom: Double, holds: Bool) {
        let c = controller(zoom: zoom)
        c.tool = .pen
        c.pointerDown(at: .zero, time: 10)
        for i in 1...80 { c.pointerMoved(to: at(Double(i) * 3, 0), time: 10 + Double(i) / 40) }
        if holds { for i in 1...7 { c.pointerMoved(to: at(240 + Double(i % 2) * 0.4, 0), time: 12 + Double(i) / 10) } }
        c.pointerUp(at: at(240, 0), time: holds ? 12.7 : 12.1)
        #expect((c.line(0) != nil) == holds)
    }

    @Test func aTapWithThePenLeavesADot() {
        let c = controller()
        c.tool = .pen
        c.drag(at(40, 40))
        #expect(c.editor.hit(at(40, 40), tolerance: 0) != nil)
        guard case .ink(let strokes) = c.editor.board.items[0].content else { return }
        #expect(strokes.map(\.points.count) == [2], "PencilKit draws nothing for a single point")
    }

    @Test func aDoubleClickOpensWhatIsThere() {
        let frame = Rect(x: 0, y: 0, width: 100, height: 100)
        for (content, types, opens) in [
            (Item.Content.sticky(Sticky(frame: frame)), true, false),
            (.link(LinkCard(frame: frame, url: "https://example.com", title: "t")), true, false),
            (.file(FileCard(frame: frame, asset: "a", name: "n")), false, true),
            (.board(BoardCard(frame: frame, board: UUID(), title: "t")), false, true),
            (.picture(Picture(frame: frame, asset: "a")), false, false),
        ] {
            let c = controller([Item(content: content)])
            let id = c.editor.board.items[0].id
            c.doubleClick(at: at(50, 50))
            #expect(c.editor.selection == [id])
            #expect((c.editingItem == id) == types && (c.activatedItem == id) == opens)
        }
        let c = controller()
        c.doubleClick(at: at(50, 60))
        #expect(c.editingItem == c.editor.board.items[0].id && c.editor.board.items[0].frame.y == 60)
    }

    @Test func theNextNoteGoesPastTheOnesAlreadyThere() {
        let notes = [0.0, 220].map { x in
            Sticky(frame: Rect(x: x, y: 0, width: 200, height: 200), text: "words", color: .green)
        }
        let c = controller(notes.map { Item(content: .sticky($0)) })
        c.addNote(beside: notes[0])
        let next = Sticky(frame: Rect(x: 440, y: 0, width: 200, height: 200), color: .green)
        #expect(c.editor.board.items[2].content == .sticky(next) && c.editingItem == c.editor.board.items[2].id)
    }
}
