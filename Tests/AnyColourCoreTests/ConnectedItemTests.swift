import Foundation
import Testing

@testable import AnyColourCore

@Suite struct ConnectedItemTests {
    private static let home = Rect(x: 0, y: 0, width: 100, height: 100)

    /// A controller that has just drawn an arrow from `source`, which covers (0, 0) to (100, 100), to `end`.
    private func drawn(
        from source: Item.Content = .shape(Shape(kind: .rectangle, frame: home)), to end: Point,
        others: [Item] = []
    ) -> CanvasController {
        let c = CanvasController(editor: Editor(board: Board(title: "b", items: [Item(content: source)] + others)))
        arrow(c, from: Point(x: 50, y: 50), to: end)
        return c
    }

    private func arrow(_ c: CanvasController, from start: Point, to end: Point) {
        c.tool = .connector(arrow: true)
        c.pointerDown(at: start, time: 0)
        c.pointerMoved(to: end, time: 0.1)
        c.pointerUp(at: end, time: 0.2)
    }

    private func line(_ c: CanvasController) -> Connector? {
        for case .connector(let line) in c.editor.board.items.map(\.content) { return line }
        return nil
    }

    @Test func theChosenItemIsAttachedReadyForTypingAndOneUndoStepWithTheLine() throws {
        let c = drawn(to: Point(x: 400, y: 50))
        let before = c.editor.board.items[0]
        #expect(c.connectedItemPoint == Point(x: 400, y: 50))
        let made = try #require(c.addConnectedItem(.shape(.ellipse)))
        #expect(line(c)?.end.item == made && line(c)?.start.item == before.id && line(c)?.end.arrow == true)
        #expect(line(c)?.end.point == Point(x: 400, y: 50), "the line keeps the length it was drawn")
        #expect(c.editor.item(made)?.frame == Rect(x: 400, y: -10, width: 160, height: 120))
        #expect(c.editingItem == made && c.editor.selection == [made])
        #expect(c.connectedItemOffer == nil)

        c.editor.undo()
        #expect(c.editor.board.items == [before])
        #expect(!c.editor.canUndo)
        c.editor.redo()
        #expect(c.editor.board.items.count == 3 && line(c)?.end.item == made)
    }

    @Test(arguments: [
        (Point(x: -300, y: 40), Point(x: -400, y: 40)), (Point(x: 60, y: 500), Point(x: 60, y: 600)),
        (Point(x: 40, y: -300), Point(x: 40, y: -400)),
    ])
    func theItemLiesBeyondTheEndWhicheverWayTheLineGoes(end: Point, middle: Point) throws {
        let c = drawn(to: end)
        let made = try #require(c.addConnectedItem(.sticky))
        #expect(c.editor.item(made)?.frame.center == middle)
    }

    @Test func onAGridTheItemStartsOnALine() throws {
        let c = drawn(to: Point(x: 403, y: 47))
        c.snapsToGrid = true
        let made = try #require(c.addConnectedItem(.shape(.star)))
        #expect(c.editor.item(made)?.frame == Rect(x: 400, y: -20, width: 160, height: 120))
    }

    @Test func turningItDownKeepsTheLooseLine() {
        let c = drawn(to: Point(x: 400, y: 50))
        c.dismissConnectedItem()
        #expect(c.connectedItemPoint == nil && c.addConnectedItem(.sticky) == nil)
        #expect(c.editor.board.items.count == 2 && line(c)?.end.item == nil)
        c.editor.undo()
        #expect(c.editor.board.items.count == 1)
    }

    @Test func nothingIsOfferedUnlessALineRunsFromAnItemToEmptyCanvas() {
        let far = Point(x: 400, y: 50)
        let box = Item(content: .shape(Shape(kind: .star, frame: Rect(x: 350, y: 0, width: 100, height: 100))))
        #expect(drawn(to: far, others: [box]).connectedItemOffer == nil, "it ends on an item")
        let other = Item(
            content: .connector(
                Connector(start: .init(point: Point(x: 400, y: 0)), end: .init(point: Point(x: 400, y: 200)))))
        #expect(drawn(to: far, others: [other]).connectedItemOffer == nil, "it ends on another line")
        #expect(drawn(to: Point(x: 90, y: 90)).connectedItemOffer == nil, "it ends where it began")

        let c = CanvasController(editor: Editor(board: Board(title: "b")))
        arrow(c, from: .zero, to: far)
        #expect(c.editor.board.items.count == 1 && c.connectedItemOffer == nil, "it starts on nothing")
    }

    @Test func theOfferEndsWhenThePersonMovesOn() {
        let c = drawn(to: Point(x: 400, y: 50))
        c.pointerDown(at: Point(x: 600, y: 600), time: 1)
        #expect(c.connectedItemOffer == nil)
        c.pointerUp(at: Point(x: 600, y: 600), time: 1.1)

        let changed = drawn(to: Point(x: 400, y: 50))
        changed.tool = .pen
        #expect(changed.connectedItemOffer == nil)

        let undone = drawn(to: Point(x: 400, y: 50))
        undone.editor.undo()
        #expect(undone.connectedItemPoint == nil && undone.addConnectedItem(.sticky) == nil)
        #expect(undone.editor.board.items.count == 1)
    }

    @Test func undoLeavesWhatSomeoneElseAddedMeanwhile() {
        let c = drawn(to: Point(x: 400, y: 50))
        let theirs = Item(content: .sticky(Sticky(frame: Rect(x: 900, y: 900, width: 50, height: 50))))
        var remote = c.editor.board
        remote.items.append(theirs)
        c.editor.integrate(remote)
        #expect(c.addConnectedItem(.sticky) != nil)
        c.editor.undo()
        #expect(c.editor.board.items.map(\.id) == [c.editor.board.items[0].id, theirs.id])
    }

    @Test func undoTakesBackEverythingInTheStepThatIsExtended() {
        let editor = Editor(board: Board(title: "", items: [Item(content: .shape(styled))]))
        let start = editor.board
        editor.selectAll()
        editor.beginTransaction()
        editor.move(by: Point(x: 10, y: 0))
        let line = editor.insert(
            .connector(Connector(start: .init(point: .zero), end: .init(point: Point(x: 9, y: 9)))))
        editor.endTransaction()
        editor.extendInsertion(of: line) { $0.title = "More" }
        editor.undo()
        #expect(editor.board == start)
        #expect(!editor.canUndo)
    }

    // MARK: Matching looks

    private func made(_ choice: ConnectedItem, from source: Item.Content) throws -> Item {
        let c = drawn(from: source, to: Point(x: 400, y: 50))
        return try #require(c.addConnectedItem(choice).flatMap(c.editor.item))
    }

    private var styled: Shape {
        var shape = Shape(
            kind: .star, frame: Self.home, fill: .purple, stroke: .red, lineWidth: 7, text: "old",
            textStyle: TextStyle(size: 30, bold: true, color: .white))
        (shape.dash, shape.shadow, shape.flipHorizontal) = (.dotted, true, true)
        return shape
    }

    @Test func aShapeMatchesTheShapeItComesFromButNotItsWordsOrKind() throws {
        guard case .shape(let next) = try made(.shape(.diamond), from: .shape(styled)).content else {
            Issue.record("expected a shape")
            return
        }
        #expect(next.kind == .diamond && next.text.isEmpty && next.flipHorizontal == nil)
        #expect(next.fill == .purple && next.stroke == .red && next.lineWidth == 7)
        #expect(next.dash == .dotted && next.shadow == true && next.textStyle == styled.textStyle)
    }

    @Test func anOutlinedShapeWithNoFillLeadsToAnother() throws {
        var hollow = styled
        hollow.fill = nil
        guard case .shape(let next) = try made(.shape(.ellipse), from: .shape(hollow)).content else { return }
        #expect(next.fill == nil && next.stroke == .red)
    }

    @Test func otherKindsTakeWhatTheyCan() throws {
        guard case .sticky(let note) = try made(.sticky, from: .shape(styled)).content,
            case .text(let box) = try made(.text, from: .shape(styled)).content
        else {
            Issue.record("expected a note and a text box")
            return
        }
        #expect(note.color == .purple && note.textStyle.color == .white)
        #expect(box.style.size == 30 && box.style.bold)
        #expect(box.style.color == .black, "white words chosen for a purple star cannot be read on the canvas")
    }

    @Test func opacityAndLayerCarryOver() throws {
        let c = CanvasController(editor: Editor(board: Board(title: "b")))
        c.editor.insert(.shape(Shape(kind: .rectangle, frame: Self.home)))
        c.editor.setOpacity(0.5)
        let layer = c.editor.addLayer(named: "A")
        c.editor.activeLayer = layer
        arrow(c, from: Point(x: 50, y: 50), to: Point(x: 400, y: 50))
        let made = try #require(c.addConnectedItem(.text).flatMap(c.editor.item))
        #expect(made.meta == ItemMeta(opacity: 0.5, layer: layer))
    }
}
