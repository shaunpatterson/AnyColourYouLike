import Foundation
import Testing

@testable import AnyColourCore

/// What presses, drags and loops do on and in a frame.
@Suite struct FramePointerTests {
    private func drag(_ c: CanvasController, _ points: (Double, Double)...) {
        let places = points.map { Point(x: $0.0, y: $0.1) }
        c.pointerDown(at: places[0], time: 0)
        for p in places.dropFirst() { c.pointerMoved(to: p, time: 0.1) }
        c.pointerUp(at: places[places.count - 1], time: 0.2)
    }

    @Test func aFrameIsPickedByItsEdgeOrTitleAndNotByTheSpaceInside() {
        let f = FrameFixture()
        let c = CanvasController(editor: f.editor)
        func picked(_ x: Double, _ y: Double) -> UUID? { c.item(at: Point(x: x, y: y))?.id }
        #expect(picked(200, 150) == nil && picked(20, 20) == nil)
        for edge in [(0.0, 150.0), (400, 150), (200, 0), (200, 300), (403, 303)] {
            #expect(picked(edge.0, edge.1) == f.frame)
        }
        #expect(picked(20, -14) == f.frame, "the title")
        #expect(picked(20, -40) == f.frame, "near enough for a finger")
        #expect(picked(300, -20) == nil, "beside the title")
        let note = f.note(10, -80)
        #expect(picked(20, -40) == note, "the room around a title gives way to what is there")
    }

    @Test func theTitleKeepsItsSizeOnScreen() {
        let f = FrameFixture()
        let c = CanvasController(editor: f.editor)
        for zoom in [0.1, 1, 6] {
            c.viewport = Viewport(origin: Point(x: -100 / zoom, y: -100 / zoom), zoom: zoom)
            #expect(c.item(at: c.viewport.toBoard(Point(x: 110, y: 86)))?.id == f.frame)
            #expect(c.item(at: c.viewport.toBoard(Point(x: 110, y: 40))) == nil)
        }
    }

    @Test func draggingInsideSelectsWhatIsThere() {
        let f = FrameFixture()
        let a = f.note(100, 100)
        let b = f.note(200, 100)
        let c = CanvasController(editor: f.editor)
        drag(c, (80, 80), (160, 160))
        #expect(f.editor.selection == [a])
        drag(c, (80, 80), (260, 160))
        #expect(f.editor.selection == [a, b])
        #expect(f.corner(f.frame) == .zero, "the frame has not moved")
        // From outside, a frame is taken whole or not at all, and stands for its contents.
        drag(c, (450, 350), (90, 90))
        #expect(f.editor.selection == [a, b])
        drag(c, (450, 350), (-50, -50))
        #expect(f.editor.selection == [f.frame])
    }

    @Test func aLoopInsideAFrameLeavesTheFrameAlone() {
        let f = FrameFixture()
        // In the very middle, which is what counts for other items.
        let note = f.note(175, 125)
        func loop(_ box: Rect) -> [Point] { box.corners }
        f.editor.finishLasso(loop(tableBox(150, 100, 100, 100)))
        #expect(f.editor.selection == [note])
        f.editor.finishLasso(loop(tableBox(-10, -10, 420, 320)))
        #expect(f.editor.selection == [f.frame])
    }

    @Test func droppingANoteInAFrameIsOneStepAndShowsWhereItWillLand() {
        let f = FrameFixture()
        let note = f.note(600, 100)
        let c = CanvasController(editor: f.editor)
        c.snapsToItems = false
        let before = f.editor.board
        c.pointerDown(at: Point(x: 625, y: 125), time: 0)
        c.pointerMoved(to: Point(x: 500, y: 125), time: 0.1)
        #expect(c.dropFrames.isEmpty)
        c.pointerMoved(to: Point(x: 225, y: 125), time: 0.2)
        #expect(c.dropFrames == [f.frame] && f.home(note) == nil)
        c.pointerUp(at: Point(x: 225, y: 125), time: 0.3)
        #expect(f.home(note) == f.frame && c.dropFrames.isEmpty)
        f.editor.undo()
        #expect(f.editor.board == before)
    }

    @Test func aDragTakenBackByAPalmLeavesNoFrameLitUp() {
        let f = FrameFixture()
        f.note(600, 100)
        let c = CanvasController(editor: f.editor)
        c.snapsToItems = false
        c.pointerDown(at: Point(x: 625, y: 125), time: 0)
        c.pointerMoved(to: Point(x: 225, y: 125), time: 0.2)
        #expect(c.dropFrames == [f.frame])
        c.letGo()
        #expect(c.dropFrames.isEmpty)
    }

    @Test func undoingSaysThatAFrameWasMovedNotAllThatIsInIt() {
        let f = FrameFixture()
        f.note(50, 50)
        f.note(150, 50)
        let before = f.editor.board
        f.move(f.frame, by: 40, 0)
        #expect(UndoNote(from: f.editor.board, to: before, redoing: false).text == "Undo Move Frame")
        let moved = f.editor.board
        f.editor.selection = [f.frame]
        f.editor.delete()
        #expect(UndoNote(from: f.editor.board, to: moved, redoing: false).text == "Undo Delete Frame")
    }

    @Test func draggingAFrameByItsTitleIsNotHeldBackByItsContents() {
        let f = FrameFixture()
        let note = f.note(100, 100)
        let c = CanvasController(editor: f.editor)
        // With alignment on, contents that counted as neighbours would keep pulling the frame back.
        drag(c, (20, -14), (23, -14), (26, -14), (29, -14), (32, -14))
        #expect(f.corner(f.frame) == Point(x: 12, y: 0) && f.corner(note) == Point(x: 112, y: 100))
    }

    @Test func theToolDrawsAFrameAndAClickMakesOne() {
        let editor = Editor(board: Board(title: ""))
        let note = editor.insert(.sticky(Sticky(frame: tableBox(100, 100, 50, 50))))
        let c = CanvasController(editor: editor)
        c.tool = .frame
        drag(c, (50, 50), (300, 250))
        #expect(c.tool == .select)
        let made = editor.selectedItems.first
        #expect(made?.frame == tableBox(50, 50, 250, 200) && made?.isContainer == true)
        #expect(editor.item(note)?.meta.container == made?.id)
        c.tool = .frame
        drag(c, (1_000, 1_000), (1_000, 1_000))
        #expect(editor.selectedItems.first?.frame == tableBox(760, 840, 480, 320))
        #expect(editor.selectedItems.first?.text == "Frame 2")
        #expect(c.rotationHandle == nil, "frames do not turn")
    }

    @Test func doubleClickingTheTitleEditsItAndTheSpaceInsideTakesText() {
        let f = FrameFixture()
        let c = CanvasController(editor: f.editor)
        c.doubleClick(at: Point(x: 20, y: -14))
        #expect(c.editingItem == f.frame)
        f.editor.setText("Plans\nfor May", of: f.frame)
        #expect(f.editor.item(f.frame)?.text == "Plans for May")
        c.doubleClick(at: Point(x: 60, y: 60))
        #expect(c.editingItem != f.frame && c.editingItem.flatMap(f.home) == f.frame)
        f.editor.setText("  ", of: f.frame)
        #expect(f.editor.item(f.frame).map(FrameTitle.text) == "Frame", "there is always a title to take hold of")
    }

    @Test func aNoteAddedBesideOneInAFrameStaysThere() {
        let f = FrameFixture()
        let note = f.note(20, 20)
        let c = CanvasController(editor: f.editor)
        guard case .sticky(let sticky)? = f.editor.item(note)?.content else { return }
        c.addNote(beside: sticky)
        #expect(f.editor.selectedItems.first?.frame.x == 90)
        #expect(f.editor.selectedItems.first?.meta.container == f.frame)
    }

    @Test func nothingJoinsAHiddenFrame() {
        let f = FrameFixture()
        let layer = f.editor.addLayer(named: "Hidden")
        f.editor.selection = [f.frame]
        f.editor.moveSelection(toLayer: layer)
        f.editor.setLayer(layer, hidden: true)
        f.editor.activeLayer = nil
        let note = f.note(100, 100)
        #expect(f.home(note) == nil)
        #expect(CanvasController(editor: f.editor).item(at: Point(x: 0, y: 150)) == nil)
    }
}
