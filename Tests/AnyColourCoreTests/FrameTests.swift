import Foundation
import Testing

@testable import AnyColourCore

@Suite struct FrameTests {
    @Test func whatIsPutInAFrameJoinsAndWhatIsTakenOutLeaves() {
        let f = FrameFixture()
        let inside = f.note(100, 100)
        let outside = f.note(600, 100)
        #expect(f.home(inside) == f.frame && f.home(outside) == nil)
        f.move(inside, by: 500, 0)
        #expect(f.home(inside) == nil)
        f.move(outside, by: -500, 0)
        #expect(f.home(outside) == f.frame)
        // It belongs where its middle is.
        f.move(outside, by: 270, 0)
        #expect(f.home(outside) == f.frame, "hanging over the edge")
        f.move(outside, by: 20, 0)
        #expect(f.home(outside) == nil)
    }

    @Test func somethingLaidOverTheWholeFrameIsNotInIt() {
        let f = FrameFixture()
        let backdrop = f.editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(-50, -50, 500, 400))))
        #expect(f.home(backdrop) == nil)
    }

    @Test func movingAFrameTakesItsContentsAlongAsOneStep() {
        let f = FrameFixture()
        let note = f.note(100, 100)
        let locked = f.note(200, 100)
        f.editor.selection = [locked]
        f.editor.setLocked(true)
        let ink = f.editor.insert(.ink([pen([Point(x: 30, y: 200), Point(x: 60, y: 220)])]))
        let loose = f.note(500, 100)
        let before = f.editor.board
        f.move(f.frame, by: 30, 7)
        #expect(f.corner(note) == Point(x: 130, y: 107))
        #expect(f.corner(locked) == Point(x: 230, y: 107), "locked in place on the frame")
        #expect(isNear(f.corner(ink), Point(x: 58, y: 205)))
        #expect(f.corner(loose) == Point(x: 500, y: 100))
        f.editor.undo()
        #expect(f.editor.board == before)
        // Selected together, nothing moves twice.
        f.move(f.frame, note, by: 10, 0)
        #expect(f.corner(note) == Point(x: 110, y: 100) && f.corner(locked) == Point(x: 210, y: 100))
    }

    /// Everything that moves a frame has to bring the contents, not only dragging.
    @Test func aligningAFrameTakesItsContentsAlong() {
        let f = FrameFixture()
        let note = f.note(100, 100)
        let far = f.note(-200, 500)
        f.editor.selection = [f.frame, far]
        f.editor.align(.left)
        #expect(f.box(f.frame).x == -200 && f.corner(note) == Point(x: -100, y: 100))
        #expect(f.home(note) == f.frame)
    }

    @Test func movingAFrameOverThingsDoesNotCollectThem() {
        let f = FrameFixture()
        let note = f.note(600, 100)
        f.move(f.frame, by: 500, 0)
        #expect(f.home(note) == nil)
        f.move(f.frame, by: -500, 0)
        #expect(f.corner(note) == Point(x: 600, y: 100))
    }

    @Test func resizingAFrameChangesWhatIsInItAndScalesNothing() {
        let f = FrameFixture()
        let kept = f.note(20, 20)
        let dropped = f.note(340, 200)
        let taken = f.note(20, 400)
        f.editor.selection = [f.frame]
        f.editor.resize(to: tableBox(0, 0, 200, 500))
        #expect(f.box(kept) == tableBox(20, 20, 50, 50) && f.home(kept) == f.frame)
        #expect(f.home(dropped) == nil && f.box(dropped) == tableBox(340, 200, 50, 50))
        #expect(f.home(taken) == f.frame)
        #expect(f.order.firstIndex(of: f.frame) == 0)
        f.editor.undo()
        #expect(f.home(dropped) == f.frame && f.home(taken) == nil)
    }

    @Test func framesNestAndMoveTogether() {
        let f = FrameFixture()
        let inner = f.editor.addFrame(tableBox(50, 50, 200, 200))
        let note = f.note(100, 100)
        #expect(f.home(inner) == f.frame && f.home(note) == inner, "the innermost one has it")
        f.move(f.frame, by: 1_000, 0)
        #expect(f.corner(inner) == Point(x: 1_050, y: 50) && f.corner(note) == Point(x: 1_100, y: 100))
        f.move(inner, by: 0, 1_000)
        #expect(f.home(inner) == nil && f.home(note) == inner)
        // A frame half way in is not in: its contents would seem to be cut in two.
        f.move(inner, by: 100, -1_000)
        f.move(inner, by: 100, 0)
        #expect(f.home(inner) == f.frame)
        let half = f.editor.addFrame(tableBox(1_300, 0, 300, 200))
        #expect(f.home(half) == nil)
    }

    @Test func aFrameNeverGoesIntoSomethingItHolds() {
        let f = FrameFixture()
        let inner = f.editor.addFrame(tableBox(20, 20, 300, 200))
        f.editor.selection = [f.frame]
        // Now small enough to lie inside the frame it holds.
        f.editor.resize(to: tableBox(100, 100, 60, 60))
        f.move(f.frame, by: 5, 5)
        #expect(f.home(f.frame) == inner && f.home(inner) == nil)
        f.move(inner, by: 100, 0)
        #expect(f.corner(f.frame) == Point(x: 205, y: 105))
    }

    @Test func drawingAFrameAroundThingsTakesThemInAndKeepsTheOrder() {
        let f = FrameFixture()
        let a = f.note(1_000, 0)
        let between = f.note(3_000, 0)
        let b = f.note(1_100, 0)
        let ring = f.editor.addFrame(tableBox(950, -50, 400, 300))
        #expect(f.home(a) == ring && f.home(b) == ring && f.home(between) == nil)
        #expect(f.order == [f.frame, ring, a, between, b])
    }

    @Test func framingTheSelectionSurroundsIt() {
        let f = FrameFixture()
        let a = f.note(1_000, 0)
        let b = f.note(1_300, 200)
        f.editor.selection = [a, b]
        f.editor.frameSelection()
        let made = f.editor.selection.first ?? a
        #expect(f.box(made) == tableBox(976, -24, 398, 298))
        #expect(f.home(a) == made && f.home(b) == made && f.editor.selection.count == 1)
        f.editor.undo()
        #expect(f.home(a) == nil && f.editor.item(made) == nil)
        // Inside a frame, the new one takes the place of what it surrounds.
        let c = f.note(150, 150)
        f.editor.selection = [c]
        f.editor.frameSelection()
        #expect(f.home(c) != f.frame && f.home(c).flatMap(f.home) == f.frame)
        f.editor.selection = []
        #expect(!f.editor.canFrameSelection)
    }

    @Test func removingAFrameKeepsItsContents() {
        let f = FrameFixture()
        let inner = f.editor.addFrame(tableBox(50, 50, 200, 200))
        let note = f.note(100, 100)
        f.editor.selection = [inner]
        f.editor.removeFrames()
        #expect(f.editor.item(inner) == nil && f.home(note) == f.frame && f.corner(note) == Point(x: 100, y: 100))
        f.editor.selection = [f.frame, note]
        f.editor.removeFrames()
        #expect(f.home(note) == nil && f.editor.selection == [note])
    }
}

/// What becomes of the contents when something is done to their frame.
@Suite struct FrameContentsTests {
    @Test func deletingAFrameDeletesItsContentsButNotLockedOnes() {
        let f = FrameFixture()
        let inner = f.editor.addFrame(tableBox(50, 50, 200, 200))
        let note = f.note(100, 100)
        let locked = f.note(300, 200)
        f.editor.selection = [locked]
        f.editor.setLocked(true)
        let before = f.editor.board
        f.editor.selection = [f.frame]
        f.editor.delete()
        #expect(f.order == [locked] && f.home(locked) == nil)
        f.editor.undo()
        #expect(f.editor.board == before && f.home(note) == inner)
        f.editor.redo()
        #expect(f.order == [locked])
    }

    @Test func copiesOfAFrameHoldCopiesOfItsContents() throws {
        let f = FrameFixture()
        let a = f.note(100, 100)
        let b = f.note(200, 100)
        let line = f.editor.insert(
            .connector(Connector(start: .init(item: a, point: .zero), end: .init(item: b, point: .zero))))
        #expect(f.home(line) == f.frame)
        f.editor.selection = [f.frame]
        f.editor.duplicate()
        let copy = try #require(f.editor.selectedItems.first)
        #expect(f.editor.selection.count == 1 && copy.isContainer && copy.meta.container == nil)
        let held = f.editor.board.items.filter { $0.meta.container == copy.id }
        #expect(held.count == 3 && Set(held.map(\.id)).isDisjoint(with: [a, b, line]))
        guard case .connector(let joined)? = held.first(where: \.isConnector)?.content else {
            Issue.record("the line was not copied")
            return
        }
        #expect(held.contains { $0.id == joined.start.item } && held.contains { $0.id == joined.end.item })
        f.editor.copy()
        f.editor.paste()
        #expect(f.editor.board.items.count == 12 && f.editor.selection.count == 1)
    }

    @Test func aCopyOfANoteAloneLandsInTheFrameUnderIt() {
        let f = FrameFixture()
        f.note(100, 100)
        f.editor.duplicate()
        #expect(f.editor.selectedItems.map(\.meta.container) == [f.frame])
        f.editor.copy()
        f.move(f.frame, by: 0, 900)
        f.editor.paste()
        #expect(f.editor.selectedItems.map(\.meta.container) == [nil])
    }

    @Test func contentsKeepInFrontOfTheirFrameWhereverItGoesInTheStack() {
        let f = FrameFixture()
        let a = f.note(100, 100)
        let b = f.note(200, 100)
        let loose = f.note(600, 0)
        f.editor.selection = [f.frame]
        f.editor.bringToFront()
        #expect(f.order == [loose, f.frame, a, b])
        f.editor.sendToBack()
        #expect(f.order == [f.frame, a, b, loose])
        f.editor.bringForward()
        #expect(f.order == [loose, f.frame, a, b])
        f.editor.sendBackward()
        #expect(f.order == [f.frame, a, b, loose])
        f.editor.selection = [b]
        f.editor.sendToBack()
        #expect(f.order == [f.frame, b, a, loose])
        let layer = f.editor.addLayer(named: "Plans")
        f.editor.selection = [f.frame]
        f.editor.moveSelection(toLayer: layer)
        #expect(f.editor.board.items.map(\.meta.layer) == [layer, layer, layer, nil])
    }

    @Test func aGroupJoinsAsOne() {
        let f = FrameFixture()
        let a = f.note(500, 100)
        let b = f.note(900, 100)
        f.editor.selection = [a, b]
        f.editor.group()
        f.editor.move(by: Point(x: -250, y: 0))
        #expect(f.home(a) == nil && f.home(b) == nil, "only a part of it is over the frame")
        f.editor.move(by: Point(x: -350, y: 0))
        #expect(f.home(a) == f.frame && f.home(b) == f.frame, "though one of them is past the edge")
    }

    @Test func framesStayUprightAndTurnWithNothing() {
        let f = FrameFixture()
        let note = f.note(100, 100)
        f.editor.selection = [f.frame]
        f.editor.rotate(by: 1)
        #expect(f.editor.item(f.frame)?.rotation == 0 && f.box(f.frame) == tableBox(0, 0, 400, 300))
        #expect(f.editor.item(note)?.rotation == 0 && f.corner(note) == Point(x: 100, y: 100))
    }

    @Test func aTableAndItsCellsGoWithTheFrame() {
        let f = FrameFixture()
        let table = f.editor.insert(.table(Table(frame: tableBox(50, 50, 200, 120), rows: 3, columns: 2)))
        let note = f.note(700, 700, side: 20, color: .yellow)
        f.editor.put(in: CellAnchor(table: table, row: 0, column: 0))
        let before = f.corner(note)
        #expect(f.home(table) == f.frame && f.home(note) == nil)
        f.move(f.frame, by: 40, 0)
        #expect(isNear(f.corner(note), before + Point(x: 40, y: 0)))
        #expect(f.editor.item(note)?.meta.cell?.table == table)
        f.editor.selection = [f.frame]
        f.editor.put(in: CellAnchor(table: table, row: 1, column: 1))
        #expect(f.editor.item(f.frame)?.meta.cell == nil, "a frame does not go into a cell")
        f.editor.selection = [note]
        f.editor.takeOutOfCells()
        #expect(f.home(note) == f.frame)
        f.editor.selection = [f.frame]
        f.editor.delete()
        #expect(f.editor.board.items.isEmpty)
    }

    @Test func strokesInAFrameShareOneDrawing() {
        let f = FrameFixture()
        for x in [40.0, 60, 80] { f.editor.addStroke(pen([Point(x: x, y: 50), Point(x: x + 10, y: 60)])) }
        #expect(f.editor.board.items.count == 2 && f.home(f.order[1]) == f.frame)
        // The next stroke is near, but on the other side of the edge.
        f.editor.addStroke(pen([Point(x: 40, y: -40), Point(x: 50, y: -30)]))
        #expect(f.editor.board.items.count == 3 && f.home(f.order[2]) == nil)
    }

    @Test func aFramesLookIsNotGivenToNewShapes() {
        var styles = InsertStyles()
        let f = FrameFixture()
        let content = f.editor.item(f.frame)?.content
        #expect(content.map { styles.remember($0) } == false)
        #expect(styles.shape(.star, frame: tableBox(0, 0, 1, 1)).container != true)
    }
}
