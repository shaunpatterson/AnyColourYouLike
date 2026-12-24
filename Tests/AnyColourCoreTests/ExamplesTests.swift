import Foundation
import Testing

@testable import AnyColourCore

/// A new board with "Central idea" joined to an example "Why", which is joined to another, "What is better".
private struct MindMap {
    let controller: CanvasController
    let root, topic, detail: UUID
}

private func mindMap() throws -> MindMap {
    let template = try #require(Templates.all.first { $0.id == "mind-map" })
    let (board, ids) = template.fill(Board(title: ""))
    let controller = CanvasController(editor: Editor(board: board))
    controller.examples = Examples(ids, on: board)
    func named(_ text: String) throws -> UUID { try #require(board.items.first { $0.text == text }?.id) }
    return MindMap(
        controller: controller, root: try named("Central idea"), topic: try named("Why"),
        detail: try named("What is better"))
}

private func lines(_ board: Board) -> [Connector] {
    board.items.compactMap { if case .connector(let line) = $0.content { line } else { nil } }
}

struct ExamplesTests {
    @Test(arguments: Templates.all)
    func clearingLeavesExactlyTheEmptyStructure(template: BoardTemplate) {
        let (board, ids) = template.fill(Board(title: "Mine"))
        let controller = CanvasController(editor: Editor(board: board))
        controller.examples = Examples(ids, on: board)
        #expect(controller.offersToClearExamples == !ids.isEmpty)
        controller.clearExamples()
        let empty = board.items.filter { !ids.contains($0.id) }
        #expect(!empty.isEmpty && controller.editor.board.items == empty)
        #expect(!controller.offersToClearExamples)
        controller.editor.undo()
        #expect(controller.editor.board == board && !controller.editor.canUndo, "it is one step")
        #expect(controller.offersToClearExamples == !ids.isEmpty, "undoing it asks again")
    }

    @Test func everyStartingPointHasExamples() {
        #expect(Templates.starters.count == 8)
        for template in Templates.starters {
            #expect(!template.fill(Board(title: "")).examples.isEmpty, "\(template.id)")
        }
    }

    @Test func whatWasMovedOrWrittenOnStaysWithItsLines() throws {
        let map = try mindMap()
        let controller = map.controller
        let root = map.root
        let topic = map.topic
        let detail = map.detail
        let editor = controller.editor
        editor.selection = [topic]
        editor.move(by: Point(x: 40, y: -30))
        controller.clearExamples()
        #expect(Set(editor.board.items.filter { !$0.isConnector }.map(\.id)) == [root, topic])
        let left = lines(editor.board)
        #expect(left.count == 1 && left.first?.start.item == root && left.first?.end.item == topic)
        #expect(!controller.offersToClearExamples, "what stays is the person's own")
        editor.undo()
        editor.setText("Because", of: detail)
        controller.clearExamples()
        #expect(editor.item(detail)?.text == "Because")
        #expect(lines(editor.board).allSatisfy { $0.start.item != nil && $0.end.item != nil }, "no line leads nowhere")
    }

    @Test func whatIsBeingTypedCounts() throws {
        let map = try mindMap()
        let controller = map.controller
        let topic = map.topic
        controller.editingItem = topic
        controller.type("Because", cell: 0)
        controller.clearExamples()
        #expect(controller.editor.item(topic)?.text == "Because" && controller.editingItem == nil)
    }

    @Test func anExampleWithTheirOwnLineOnItStays() throws {
        let map = try mindMap()
        let controller = map.controller
        let root = map.root
        let detail = map.detail
        let editor = controller.editor
        let mine = editor.insert(.sticky(Sticky(frame: Rect(x: 900, y: 0, width: 100, height: 100))))
        editor.insert(
            .connector(Connector(start: .init(item: mine, point: .zero), end: .init(item: detail, point: .zero))))
        controller.clearExamples()
        #expect(Set(editor.board.items.filter { !$0.isConnector }.map(\.id)) == [root, mine, detail])
        #expect(lines(editor.board).count == 1)
    }

    /// All that can go is a line that leads nowhere, as something of the person's own is joined to every example.
    @Test func theQuestionComesBackWithNothingButALine() throws {
        let map = try mindMap()
        let editor = map.controller.editor
        editor.selection = [map.root]
        editor.delete()
        let mine = editor.insert(.sticky(Sticky(frame: Rect(x: 900, y: 0, width: 100, height: 100))))
        for item in editor.board.items where !item.isConnector && item.id != mine {
            editor.insert(
                .connector(Connector(start: .init(item: mine, point: .zero), end: .init(item: item.id, point: .zero))))
        }
        let before = editor.board
        #expect(map.controller.offersToClearExamples)
        map.controller.clearExamples()
        #expect(editor.board != before && !map.controller.offersToClearExamples)
        editor.undo()
        #expect(editor.board == before && map.controller.offersToClearExamples)
    }

    @Test func aNoteWrittenOnByHandStaysWithTheWriting() throws {
        let template = try #require(Templates.all.first { $0.id == "kanban" })
        let (board, ids) = template.fill(Board(title: ""))
        let controller = CanvasController(editor: Editor(board: board))
        controller.examples = Examples(ids, on: board)
        let note = try #require(board.items.first { $0.text == "Build the prototype" })
        let middle = note.frame.center
        controller.editor.addStroke(inkLine(middle.x - 20, middle.y, to: middle.x + 20, middle.y))
        controller.clearExamples()
        let left = Set(controller.editor.board.items.map(\.id)).subtracting(board.items.map(\.id))
        #expect(left.count == 1 && controller.editor.item(note.id) != nil)
        let others = ids.subtracting([note.id])
        #expect(others.allSatisfy { controller.editor.item($0) == nil })
    }

    @Test func deletingAnExampleOrMovingTheRestIsNoReasonToKeepTheOthers() throws {
        let map = try mindMap()
        let controller = map.controller
        let root = map.root
        let topic = map.topic
        let editor = controller.editor
        editor.selection = [topic]
        editor.delete()
        editor.selection = [root]
        editor.move(by: Point(x: 0, y: 300))
        controller.clearExamples()
        #expect(editor.board.items.map(\.id) == [root])
    }

    @Test func aLineLedElsewhereStays() throws {
        let map = try mindMap()
        let controller = map.controller
        let root = map.root
        let topic = map.topic
        let editor = controller.editor
        let line = try #require(
            editor.board.items.first {
                guard case .connector(let line) = $0.content else { return false }
                return line.end.item == topic
            })
        editor.update(line.id) { content in
            guard case .connector(var line) = content else { return }
            line.end = .init(point: Point(x: 0, y: 900))
            content = .connector(line)
        }
        controller.clearExamples()
        #expect(editor.board.items.map(\.id) == [root, line.id])
    }

    @Test func nothingIsAskedOrTakenWhileReading() throws {
        let map = try mindMap()
        let controller = map.controller
        let before = controller.editor.board
        controller.isReading = true
        #expect(!controller.offersToClearExamples)
        controller.clearExamples()
        #expect(controller.editor.board == before)
        controller.isReading = false
        #expect(controller.offersToClearExamples)
    }

    /// Notes that lie on a hexagon map or on ruled boxes have to line up with the paper.
    @Test func theMapFitsItsPaper() throws {
        let template = try #require(Templates.starters.first { $0.id == "game-map" })
        let (board, _) = template.fill(Board(title: ""))
        #expect(board.paper == .hexagons && board.showsGrid)
        let cells = HexGrid(spacing: board.gridSpacing)
        let tiles = board.items.filter {
            if case .shape(let shape) = $0.content { shape.kind == .hexagon } else { false }
        }
        #expect(tiles.count > 20)
        #expect(tiles.allSatisfy { cells.center(nearest: $0.frame.center).distance(to: $0.frame.center) < 0.01 })
        #expect(Set(tiles.map { "\($0.frame.center)" }).count == tiles.count, "one tile to a cell")
    }
}
