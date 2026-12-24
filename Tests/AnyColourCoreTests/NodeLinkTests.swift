import Foundation
import Testing

@testable import AnyColourCore

/// Drawing nodes and lines out of the one that is selected.
@Suite struct NodeLinkTests {
    private func controller(_ kind: NodeKind = .main, others: [Item] = []) -> (CanvasController, UUID) {
        let node = MapTheme.earth.makeNode("Record", kind, at: .zero, id: UUID())
        let c = CanvasController(editor: Editor(board: Board(title: "", items: [node] + others)))
        c.viewport = Viewport(origin: Point(x: -500, y: -400), zoom: 1)
        c.editor.selection = [node.id]
        return (c, node.id)
    }

    private func drag(_ c: CanvasController, to end: Point, handle: Int = 1) {
        let start = c.linkHandles[handle]
        c.pointerDown(at: start, time: 0)
        for share in [0.3, 0.7, 1] {
            let p = c.viewport.toView(end)
            c.pointerMoved(
                to: Point(x: start.x + (p.x - start.x) * share, y: start.y + (p.y - start.y) * share), time: share)
        }
        c.pointerUp(at: c.viewport.toView(end), time: 1.1)
    }

    private func line(_ c: CanvasController) -> Connector? {
        c.editor.board.items.lazy.compactMap { if case .connector(let line) = $0.content { line } else { nil } }.last
    }

    @Test func lettingGoOnEmptyBoardMakesTheNextNodeReadyForItsNameAndThenItsLine() throws {
        let (c, record) = controller()
        drag(c, to: Point(x: 300, y: 150))
        let made = try #require(c.editingItem.flatMap(c.editor.item))
        #expect(made.meta.mapPart?.node == .item && made.frame.center == Point(x: 300, y: 150))
        #expect(line(c)?.start.item == record && line(c)?.end.item == made.id && line(c)?.end.arrow == true)
        #expect(c.linkPreview.isEmpty && c.editor.board.items.count == 3)

        c.typing?.edited("Chunk", caret: 5)
        #expect(c.typing?.endsName() == true)
        #expect(c.editingItem.flatMap(c.editor.item)?.isConnector == true, "now the words of the line")
        c.type("has", cell: 0)
        c.finishLabel()
        #expect(line(c)?.label == "has" && c.editor.selection == [made.id] && c.editingItem == nil)
        #expect(c.editor.item(made.id)?.text == "Chunk")
        for _ in 0..<3 { c.editor.undo() }
        #expect(c.editor.board.items.map(\.id) == [record] && !c.editor.canUndo)
    }

    @Test func theNextOneIsLikeTheOnesBefore() throws {
        let (c, record) = controller()
        drag(c, to: Point(x: 300, y: 0))
        c.editingItem = nil
        c.editor.setNodeKind(.faded)
        c.editor.selection = [
            try #require(line(c)?.end.item == nil ? nil : c.editor.board.items.first(where: \.isConnector)?.id)
        ]
        c.editor.setLineKind(.dashed)
        c.editor.selection = [record]
        drag(c, to: Point(x: 0, y: 300), handle: 0)
        #expect(c.editor.selectedItems.first?.meta.mapPart?.node == .faded && line(c)?.dash == .dashed)
    }

    @Test func lettingGoOnANodeJoinsTheTwoAndAsksForTheWords() {
        let other = MapTheme.earth.makeNode("Chunk", .item, at: Point(x: 300, y: 0), id: UUID())
        let (c, record) = controller(others: [other])
        drag(c, to: Point(x: 310, y: 20))
        #expect(c.editor.board.items.count == 3 && line(c)?.end.item == other.id)
        #expect(c.editingItem.flatMap(c.editor.item)?.isConnector == true)
        c.finishLabel()
        #expect(c.editor.selection == [other.id])
        // A second line does not lie on the first.
        c.editor.selection = [record]
        drag(c, to: Point(x: 300, y: 0))
        let middles = c.editor.board.items.compactMap {
            if case .connector(let line) = $0.content { line.middle } else { nil }
        }
        #expect(middles.count == 2 && middles[0].distance(to: middles[1]) > 20)
    }

    @Test func aTapOrAKeyPutsNodesWhereThereIsRoom() {
        let (c, record) = controller()
        for _ in 0..<12 {
            c.editor.selection = [record]
            c.pointerDown(at: c.linkHandles[1], time: 0)
            c.pointerUp(at: c.linkHandles[1], time: 0.1)
            c.editingItem = nil
        }
        c.addConnectedNode(to: record)
        let boxes = c.editor.board.items.filter { !$0.isConnector }.map(\.bounds)
        #expect(boxes.count == 14)
        for (i, box) in boxes.enumerated() { #expect(!boxes[(i + 1)...].contains { $0.isWithin(0, of: box) }) }
    }

    @Test func anOrdinaryShapeLeadsToAnotherLikeIt() {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        c.viewport = Viewport(origin: Point(x: -500, y: -400), zoom: 1)
        let box = Shape(kind: .diamond, frame: Rect(x: 0, y: 0, width: 90, height: 70), fill: .purple, text: "Old")
        c.editor.insert(.shape(box))
        drag(c, to: Point(x: 300, y: 35))
        guard case .shape(let next) = c.editor.selectedItems.first?.content else {
            Issue.record("expected a shape")
            return
        }
        #expect(next.kind == .diamond && next.fill == .purple && next.text.isEmpty)
        #expect(next.frame == Rect(x: 255, y: 0, width: 90, height: 70))
    }

    @Test func thereIsNoHandleWhereNothingCanBeJoined() {
        let (c, record) = controller()
        #expect(c.linkHandles.count == 2)
        c.editingItem = record
        #expect(c.linkHandles.isEmpty)
        c.editingItem = nil
        c.editor.setLocked(true)
        #expect(c.linkHandles.isEmpty)
        c.editor.setLocked(false)
        c.isReading = true
        #expect(c.linkHandles.isEmpty && c.addConnectedNode(to: record) == nil)
    }

    /// Tapping away is how people finish typing, and nothing shows that there is a handle.
    @Test func aTapThatEndsTypingMakesNoNode() {
        let (c, record) = controller()
        let handle = c.linkHandles[1]
        c.editingItem = record
        c.pointerDown(at: handle, time: 0)
        c.pointerUp(at: handle, time: 0.1)
        #expect(c.editor.board.items.count == 1)
    }

    @Test func aNodeGrowsWithItsNameInTheSameStep() throws {
        let (c, record) = controller(.item)
        let before = c.editor.board
        c.editingItem = record
        c.typing?.edited("Responsibilities of the department", caret: 5)
        c.editingItem = nil
        let box = try #require(c.editor.item(record)).frame
        #expect(box.width > 130 && box.center == .zero)
        c.editor.undo()
        #expect(c.editor.board == before)
    }
}
