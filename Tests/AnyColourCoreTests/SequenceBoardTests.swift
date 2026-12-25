import Foundation
import Testing

@testable import AnyColourCore

/// A diagram on a board, changed there by hand and in the builder.
struct SequenceBoardTests {
    private static let small = "sequenceDiagram\nA->>B: one\nB-->>A: two\nNote over B: three"

    private func part(_ key: String, _ editor: Editor) throws -> Item {
        try #require(editor.board.items.first { $0.meta.part?.key == key })
    }

    private func change(
        _ editor: Editor, _ frame: UUID, tidied: Bool = false, _ body: (inout SequenceDiagram) -> Void
    ) throws {
        let known = try #require(editor.sequence(in: frame))
        var next = known.diagram
        body(&next)
        editor.update(known, to: next, known.theme, tidied: tidied)
    }

    private func line(_ item: Item) throws -> Connector {
        guard case .connector(let line) = item.content else { throw CocoaError(.coderInvalidValue) }
        return line
    }

    @Test func itIsOrdinaryItemsInAFrameAndOneStepToUndo() throws {
        let (editor, frame) = try SequenceFixture.editor(SequenceFixture.login)
        #expect(editor.selection == [frame] && editor.item(frame)?.text == "Sign In with OAuth")
        #expect(editor.board.items.dropFirst().allSatisfy { $0.meta.container == frame })
        #expect(try part("0.line", editor).text == "1. Tap “Sign In”")
        let known = try #require(editor.sequence(in: frame))
        #expect(known.byHand.isEmpty && known.diagram == SequenceDiagram(SequenceFixture.login))
        editor.undo()
        #expect(editor.board.items.isEmpty && !editor.canUndo)
        editor.redo()
        editor.move(by: Point(x: 70, y: -30))
        #expect(try #require(editor.sequence(in: frame)).byHand.isEmpty, "moving all of it moves no part")
    }

    @Test func changingItIsOneStepAndKeepsWhatIsStillThere() throws {
        let (editor, frame) = try SequenceFixture.editor(Self.small)
        let before = editor.board
        let two = try part("1.line", editor)
        let sticker = editor.insert(.sticky(Sticky(frame: two.frame.insetBy(-10), text: "Mine")))
        let place = try #require(editor.item(sticker)).frame
        try change(editor, frame) { diagram in
            diagram.insert([.init(.message(.init(from: "A", to: "B", words: "new")))], at: 1)
        }
        let moved = try part("2.line", editor)
        #expect(moved.id == two.id && moved.frame.y > two.frame.y && moved.text == "two")
        #expect(try part("1.line", editor).text == "new")
        let shift = moved.frame.y - two.frame.y
        #expect(abs(try #require(editor.item(sticker)).frame.y - place.y - shift) < 0.01, "it goes along")
        #expect(editor.item(sticker)?.text == "Mine" && editor.item(frame)?.sequence?.text.contains("new") == true)
        editor.undo()
        editor.undo()
        #expect(editor.board == before)
    }

    @Test func whatWasTypedOrDeletedOnTheBoardIsInTheBuilder() throws {
        let (editor, frame) = try SequenceFixture.editor(
            "sequenceDiagram\nautonumber\nloop x\nA->>B: one\nend\nB->>A: two")
        editor.setText("Ann", of: try part("@A.box", editor).id)
        editor.setText("1. first", of: try part("1.line", editor).id)
        editor.setText("Repeat: daily", of: try part("0.tag", editor).id)
        editor.setText("Talk", of: frame)
        editor.selection = [try part("3.line", editor).id]
        editor.delete()
        let diagram = try #require(editor.sequence(in: frame)).diagram
        #expect(diagram.title == "Talk" && diagram.name(of: "A") == "Ann")
        #expect(
            diagram.steps.map(\.kind) == [
                .open(.loop, words: "daily"), .message(.init(from: "A", to: "B", words: "first")), .close,
            ])
    }

    @Test func whatWasMovedAndRestyledStaysUntilItIsPutBack() throws {
        let (editor, frame) = try SequenceFixture.editor(Self.small)
        let (note, one) = (try part("2.note", editor), try part("0.line", editor))
        editor.selection = [note.id]
        editor.move(by: Point(x: 40, y: 12))
        editor.setColor(.red)
        editor.selection = [one.id]
        editor.setLineStyle { $0.lineWidth = 7 }
        editor.selection = [try part("@A.life", editor).id]
        editor.delete()
        let known = try #require(editor.sequence(in: frame))
        #expect(known.byHand == .init(moved: 1, restyled: 2, missing: 1))
        #expect(known.byHand.words == "You have moved 1 part, restyled 2, and deleted 1 by hand.")

        try change(editor, frame) { $0.insert([.init(.message(.init(from: "B", to: "A", words: "zero")))], at: 0) }
        let now = try part("3.note", editor)
        guard case .shape(let shape) = now.content else { return }
        #expect(shape.fill == .red && now.id == note.id && now.frame.x == note.frame.x + 40)
        #expect(now.frame.y > note.frame.y + 12)
        let shown = known.items(of: try #require(editor.sequence(in: frame)).diagram, known.theme, tidied: false)
        #expect(shown.first?.frame.x == 0 && shown.first?.sequence != nil)
        #expect(shown.contains { $0.text == "zero" } && shown.count == editor.board.items.count)
        #expect(try line(part("1.line", editor)).lineWidth == 7)
        #expect(!editor.board.items.contains { $0.meta.part?.key == "@A.life" })
        #expect(try #require(editor.sequence(in: frame)).byHand == known.byHand, "and it is still known to be")

        try change(editor, frame, tidied: true) { _ in }
        #expect(try #require(editor.sequence(in: frame)).byHand.isEmpty)
        #expect(try line(part("@A.life", editor)).start.item == part("@A.box", editor).id)
        #expect(try part("3.note", editor).id == note.id)
    }

    @Test func aNewThemeRecolorsAllButWhatWasColoredByHand() throws {
        let (editor, frame) = try SequenceFixture.editor(Self.small)
        editor.selection = [try part("0.line", editor).id]
        editor.setColor(.purple)
        let known = try #require(editor.sequence(in: frame))
        editor.update(known, to: known.diagram, .ocean)
        #expect(try line(part("0.line", editor)).color == .purple)
        #expect(try line(part("1.line", editor)).color == SequenceTheme.ocean.color(of: 1))
        #expect(editor.sequence(in: frame)?.theme == .ocean)
    }

    @Test func aCopyIsADiagramOfItsOwn() throws {
        let (editor, frame) = try SequenceFixture.editor(Self.small)
        editor.duplicate()
        let copy = try #require(editor.selectedSequence?.id)
        #expect(copy != frame)
        try change(editor, copy) { $0.participants[0].name = "Copy" }
        #expect(editor.sequence(in: frame)?.diagram.name(of: "A") == "A")
        #expect(editor.sequence(in: copy)?.diagram.name(of: "A") == "Copy")
    }

    @Test func somebodyElseMayHaveChangedItMeanwhile() throws {
        let (editor, frame) = try SequenceFixture.editor(Self.small)
        let known = try #require(editor.sequence(in: frame))
        let note = try part("2.note", editor).id
        try change(editor, frame) { $0.steps.removeFirst() }
        var mine = known.diagram
        mine.participants[1].name = "Bea"
        editor.update(known, to: mine, known.theme)
        #expect(editor.sequence(in: frame)?.diagram == mine)
        #expect(try part("2.note", editor).id == note)
        #expect(Set(editor.board.items.compactMap { $0.meta.part?.key }).count == editor.board.items.count)
    }

    @Test func aDoubleClickOpensItAnywhereButOnWhatSomebodyAdded() throws {
        let (editor, frame) = try SequenceFixture.editor(Self.small, at: .zero)
        let controller = CanvasController(editor: editor)
        let note = editor.insert(.sticky(Sticky(frame: Rect(x: 4, y: 4, width: 20, height: 20))))
        let arrow = try part("1.line", editor).frame.center
        controller.doubleClick(at: arrow)
        let request = try #require(controller.sequenceRequest)
        #expect(request.known?.diagram.place(of: try #require(request.step)) == 1)
        #expect(controller.editingItem == nil && editor.selection == [frame])
        controller.sequenceRequest = nil
        controller.doubleClick(at: Point(x: 60, y: 6))
        #expect(controller.sequenceRequest?.step == nil && controller.sequenceRequest?.known?.frame == frame)
        controller.sequenceRequest = nil
        controller.doubleClick(at: Point(x: 10, y: 10))
        #expect(controller.sequenceRequest == nil && controller.editingItem == note)
        #expect(controller.askForSequence(in: frame) && controller.editingItem == nil)
        controller.editingItem = note
        controller.askForSequence()
        #expect(controller.sequenceRequest?.known == nil && controller.editingItem == nil)
        editor.selection = [frame]
        editor.setLocked(true)
        #expect(!controller.askForSequence(in: frame))
    }

    @Test func aDamagedSourceIsAnEmptyDiagramAndNoReasonToLoseTheBoard() throws {
        let shape = """
            {"kind":"rectangle","frame":{"x":0,"y":0,"width":9,"height":9},"lineWidth":1,"text":"","container":true,
            "textStyle":{"size":1,"bold":false,"italic":false,"alignment":"center","list":"plain",
            "color":{"r":0,"g":0,"b":0,"a":1}},"sequence":[7]}
            """
        let read = try JSONDecoder().decode(Shape.self, from: Data(shape.utf8))
        #expect(read.sequence?.diagram.isEmpty == true && read.sequence?.look == .spectrum)
        let line = #"{"a":"wavy"}"#
        #expect(try JSONDecoder().decode([String: Connector.Tip].self, from: Data(line.utf8)) == ["a": .filled])
    }
}
