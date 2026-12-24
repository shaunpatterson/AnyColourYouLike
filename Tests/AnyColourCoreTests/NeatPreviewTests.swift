import Foundation
import Testing

@testable import AnyColourCore

/// A board with one line of writing spread over two drawings, both selected, and a note.
@MainActor
private func written() -> (controller: CanvasController, strokes: [Stroke]) {
    let strokes = Writer.wobbly.write(["we did not expect rain today"], seed: 3).strokes
    let items = [strokes.prefix(9), strokes.dropFirst(9)].map { Item(content: .ink(Array($0))) }
    let note = Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 400, width: 100, height: 100))))
    let controller = CanvasController(editor: Editor(board: Board(title: "b", items: items + [note])))
    controller.editor.selection = Set(items.map(\.id))
    return (controller, strokes)
}

private func ink(_ board: Board) -> [Stroke] {
    board.items.flatMap { item -> [Stroke] in
        if case .ink(let strokes) = item.content { strokes } else { [] }
    }
}

@MainActor
@Suite struct NeatPreviewTests {
    @Test func theSliderShowsNeaterWritingAndDoneIsOneStepToUndo() {
        let (controller, strokes) = written()
        let before = controller.editor.board
        controller.beginNeatening()
        controller.neaten(by: 0.2)
        let slight = ink(controller.shownBoard)
        controller.neaten(by: 1)
        #expect(ink(controller.shownBoard) == Neatening(strokes).strokes(at: 1), "both drawings are read as one line")
        #expect(slight != ink(controller.shownBoard) && slight != strokes)
        #expect(controller.editor.board == before && !controller.editor.canUndo, "nothing is changed yet")

        let shown = controller.shownBoard
        controller.finishNeatening()
        #expect(controller.neatening == nil && controller.editor.board == shown)
        controller.editor.undo()
        #expect(controller.editor.board == before && !controller.editor.canUndo)
    }

    @Test func cancelOrNoStrengthLeavesTheBoardAlone() {
        let (controller, _) = written()
        let before = controller.editor.board
        controller.beginNeatening()
        controller.cancelNeatening()
        #expect(controller.shownBoard == before)
        controller.beginNeatening()
        controller.neaten(by: 0)
        controller.finishNeatening()
        #expect(controller.editor.board == before && !controller.editor.canUndo)
    }

    @Test func turningToSomethingElseKeepsWhatIsShown() {
        for turnAway in [
            { (c: CanvasController) in c.tool = .pen }, { $0.pointerDown(at: Point(x: 900, y: 900), time: 0) },
        ] {
            let (controller, _) = written()
            controller.beginNeatening()
            let shown = controller.shownBoard
            turnAway(controller)
            #expect(controller.neatening == nil && controller.editor.board == shown)
        }
    }

    @Test func aDrawingChangedMeanwhileIsNotOverwritten() {
        let (controller, strokes) = written()
        controller.beginNeatening()
        let first = controller.editor.board.items[0].id
        controller.editor.update(first) { $0 = .ink([strokes[0]]) }
        controller.checkNeatening()
        #expect(controller.neatening != nil, "the other drawing can still be neatened")
        controller.finishNeatening()
        #expect(controller.editor.item(first)?.content == .ink([strokes[0]]))
        #expect(controller.editor.board.items[1].content != .ink(Array(strokes.dropFirst(9))))

        let (deleted, _) = written()
        deleted.beginNeatening()
        deleted.editor.delete()
        deleted.checkNeatening()
        #expect(deleted.neatening == nil)
    }

    @Test func onlyDrawingsThatCanBeChangedAreNeatened() {
        let (controller, strokes) = written()
        controller.editor.setLocked(true)
        #expect(!controller.canNeaten)
        controller.beginNeatening()
        #expect(controller.neatening == nil)
        controller.editor.setLocked(false)
        controller.editor.selection = [controller.editor.board.items[2].id]
        #expect(!controller.canNeaten, "a note is not handwriting")

        controller.editor.selection = [controller.editor.insert(.ink([drawn([at(0, 0), at(300, 10)])]))]
        controller.beginNeatening()
        #expect(controller.neatening?.foundWriting == false)
        #expect(ink(controller.editor.board).prefix(strokes.count) == strokes[...])
    }
}
