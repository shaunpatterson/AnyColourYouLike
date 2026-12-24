import Foundation
import Testing

@testable import AnyColourCore

struct CoverTests {
    /// A question, its answer under a cover to the right of it, and a second answer covered below.
    private struct Quiz {
        let editor = Editor(board: Board(title: ""))
        let controller: CanvasController
        let answer: UUID
        let first: UUID
        let second: UUID

        init() throws {
            func note(_ text: String, _ x: Double, _ y: Double) -> Item.Content {
                .sticky(Sticky(frame: tableBox(x, y, 100, 100), text: text))
            }
            editor.insert(note("Capital of France?", 0, 0))
            answer = editor.insert(note("Paris", 200, 0))
            editor.coverSelection()
            first = try #require(editor.selection.first)
            editor.insert(note("Rome", 200, 300))
            editor.coverSelection()
            second = try #require(editor.selection.first)
            editor.selection = []
            controller = CanvasController(editor: editor)
        }

        func tap(_ x: Double, _ y: Double) {
            controller.pointerDown(at: Point(x: x, y: y), time: 0)
            controller.pointerUp(at: Point(x: x, y: y), time: 0.1)
        }
    }

    @Test func tappingACoverShowsWhatIsUnderItAndTappingAgainHidesIt() throws {
        let quiz = try Quiz()
        let (c, before) = (quiz.controller, quiz.editor.board)
        #expect(c.summary == "5 items: Capital of France?")
        quiz.tap(250, 50)
        #expect(c.summary == "5 items: Capital of France?, Paris")
        #expect(c.openedCovers.map(\.id) == [quiz.first] && quiz.editor.selection.isEmpty)
        quiz.tap(250, 50)
        #expect(c.summary == "5 items: Capital of France?" && c.openedCovers.isEmpty)
        #expect(quiz.editor.board == before, "what is open is not part of the board")
    }

    @Test(arguments: [Tool.select, .hand, .laser])
    func coversOpenWhilePointingAndScrollingToo(tool: Tool) throws {
        let quiz = try Quiz()
        quiz.controller.tool = tool
        quiz.tap(250, 50)
        #expect(quiz.controller.openCovers == [quiz.first])
        // A drag is not a tap.
        quiz.controller.pointerDown(at: Point(x: 250, y: 50), time: 1)
        quiz.controller.pointerMoved(to: Point(x: 290, y: 50), time: 1.1)
        quiz.controller.pointerUp(at: Point(x: 290, y: 50), time: 1.2)
        #expect(quiz.controller.openCovers == [quiz.first])
    }

    @Test func aLockedCoverStillOpens() throws {
        let quiz = try Quiz()
        quiz.editor.selectAll()
        quiz.editor.setLocked(true)
        quiz.editor.selection = []
        quiz.tap(250, 50)
        #expect(quiz.controller.openCovers == [quiz.first])
        // Nor does dragging it do anything but select it.
        let before = quiz.editor.board
        quiz.controller.pointerDown(at: Point(x: 250, y: 50), time: 1)
        quiz.controller.pointerMoved(to: Point(x: 350, y: 50), time: 1.1)
        quiz.controller.pointerUp(at: Point(x: 350, y: 50), time: 1.2)
        #expect(quiz.editor.board == before && quiz.editor.selection == [quiz.first])
    }

    @Test func aCoverIsMovedByDraggingAndPickedUpByTappingTwice() throws {
        let quiz = try Quiz()
        let c = quiz.controller
        c.snapsToItems = false
        c.pointerDown(at: Point(x: 250, y: 50), time: 0)
        c.pointerMoved(to: Point(x: 260, y: 50), time: 0.1)
        c.pointerMoved(to: Point(x: 350, y: 50), time: 0.2)
        c.pointerUp(at: Point(x: 350, y: 50), time: 0.3)
        #expect(quiz.editor.item(quiz.first)?.frame.x == 294 && c.openCovers.isEmpty)
        #expect(quiz.editor.item(quiz.answer)?.frame.x == 200, "what was under it stays")
        quiz.editor.selection = []
        quiz.tap(250 + 100, 50)
        quiz.tap(250 + 100, 50)
        c.doubleClick(at: Point(x: 350, y: 50))
        #expect(quiz.editor.selection == [quiz.first] && c.openCovers.isEmpty && c.editingItem == nil)
    }

    @Test func aTapOfThePencilOpensACoverInsteadOfWritingOnIt() throws {
        let quiz = try Quiz()
        quiz.controller.finishPencil(drawn([at(250, 50), at(250.5, 50)], wobble: 0), heldStill: false)
        #expect(quiz.controller.openCovers == [quiz.first] && quiz.editor.board.items.count == 5)
    }

    @Test func coversOpenOneByOneInReadingOrder() throws {
        let quiz = try Quiz()
        let c = quiz.controller
        #expect(c.nextCover(in: nil)?.id == quiz.first)
        #expect(c.nextCover(in: tableBox(0, 250, 500, 500))?.id == quiz.second, "only what is on show")
        c.toggleCover(quiz.first)
        #expect(c.nextCover(in: nil)?.id == quiz.second)
        c.openAllCovers()
        #expect(c.nextCover(in: nil) == nil)
        c.closeAllCovers()
        #expect(c.nextCover(in: nil)?.id == quiz.first)
    }

    @Test func twoPeopleOnOneBoardOpenDifferentCovers() throws {
        let quiz = try Quiz()
        let other = CanvasController(editor: Editor(board: quiz.editor.board))
        quiz.controller.toggleCover(quiz.first)
        other.toggleCover(quiz.second)
        #expect(quiz.controller.summary.contains("Paris") && !quiz.controller.summary.contains("Rome"))
        #expect(other.summary.contains("Rome") && !other.summary.contains("Paris"))
    }

    @Test func whatIsOnTopOfACoverOrBesideItIsNotHidden() throws {
        let quiz = try Quiz()
        quiz.editor.insert(.text(TextBox(frame: tableBox(210, 10, 50, 20), text: "Tap me")))
        #expect(quiz.controller.summary.contains("Tap me"))
        let partly = quiz.editor.insert(.text(TextBox(frame: tableBox(150, 20, 100, 20), text: "It is Paris")))
        quiz.editor.sendToBack()
        #expect(!quiz.controller.summary.contains("It is Paris"), "not even when only part of it is covered")
        #expect(quiz.controller.hiding(try #require(quiz.editor.item(partly))) == .part)
    }

    @Test func aSeeThroughShapeBecomesSolidAsACoverAndUndoTakesItBack() throws {
        let editor = Editor(board: Board(title: ""))
        let shape = Shape(kind: .ellipse, frame: tableBox(0, 0, 100, 100), fill: nil, stroke: .black)
        let id = editor.insert(.shape(shape))
        editor.setOpacity(0.3)
        let before = editor.board
        #expect(editor.selectionCovers == [false])
        editor.setCover(true)
        let cover = try #require(editor.item(id))
        guard case .shape(let solid) = cover.content else { return }
        #expect(cover.isCover && solid.fill?.a == 1 && cover.meta.opacity == nil)
        editor.undo()
        #expect(editor.board == before)
    }

    @Test func aFrameOrPictureIsNeverACoverWhateverAFileSays() {
        var frame = strangeFrame(UUID(), tableBox(0, 0, 100, 100), in: nil)
        frame.meta.cover = true
        var ink = Item(content: .ink([drawn([at(0, 0), at(50, 50)])]))
        ink.meta.cover = true
        #expect(Board(title: "", items: [frame, ink]).covers.isEmpty)
    }
}
