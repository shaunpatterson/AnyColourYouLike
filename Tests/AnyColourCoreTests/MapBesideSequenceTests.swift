import Foundation
import Testing

@testable import AnyColourCore

/// Maps and sequence diagrams are both shapes and lines, and share a board.
@Suite struct MapBesideSequenceTests {
    /// A map and a diagram, with what each is made of.
    private func both() throws -> (controller: CanvasController, diagram: [Item]) {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        let diagram = try #require(SequenceDiagram(SequenceFixture.login)).items(.ocean)
        c.editor.change { $0.items = diagram }
        c.askForMap()
        c.answer(
            try #require(c.mapRequest), with: KnowledgeText("Hub -> A, B, C\nA -> B"), theme: .earth, biggerHubs: false,
            in: Rect(x: 4_000, y: 0, width: 800, height: 600))
        let ids = Set(diagram.map(\.id))
        return (c, c.editor.board.items.filter { ids.contains($0.id) })
    }

    @Test func nothingDoneToMapsTouchesADiagram() throws {
        let (c, diagram) = try both()
        let ids = Set(diagram.map(\.id))
        for selection in [[], ids, Set(c.editor.board.items.map(\.id))] {
            c.editor.selection = selection
            #expect(c.editor.knowledgeMap.ids.isDisjoint(with: ids))
            c.editor.arrangeMap(biggerHubs: true)
            c.editor.setMapTheme(.candy)
            c.editor.setNodeKind(.main)
            c.editor.setLineKind(.strong)
            #expect(c.editor.board.items.filter { ids.contains($0.id) } == diagram)
        }
        #expect(c.editor.board.items.contains { $0.meta.mapPart?.look == .candy })
    }

    @Test func noPartOfADiagramHasAPlus() throws {
        let (c, diagram) = try both()
        for item in diagram {
            c.editor.selection = [item.id]
            #expect(c.linkHandles.isEmpty && c.addConnectedNode(to: item.id) == nil)
        }
        c.editor.selection = [try #require(c.editor.board.items.last).id]
        #expect(c.linkHandles.count == 2)
    }

    @Test func aMapIsNoPartOfADiagram() throws {
        let (c, diagram) = try both()
        let ids = Set(diagram.map(\.id))
        let map = c.editor.board.items.filter { !ids.contains($0.id) }
        #expect(map.count == 8 && map.allSatisfy { $0.meta.part == nil && $0.meta.mapPart != nil })
        #expect(diagram.allSatisfy { $0.meta.part != nil && $0.meta.mapPart == nil })
        #expect(map.allSatisfy { !c.askForSequence(in: $0.id) })
        let frame = try #require(diagram.first { $0.sequence != nil })
        #expect(SequenceOnBoard(frame, among: c.editor.board.items)?.byHand.isEmpty == true)
    }
}
