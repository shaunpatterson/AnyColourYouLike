import Foundation
import Testing

@testable import AnyColourCore

@Suite struct ExtrasTests {
    @Test func newItemFieldsSurviveSavingAndReloading() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let layer = Layer(name: "Notes", hidden: true)
        var shape = Shape(kind: .star, frame: Rect(x: 0, y: 0, width: 50, height: 50))
        (shape.dash, shape.shadow) = (.dotted, true)
        let meta = ItemMeta(opacity: 0.5, link: "https://example.com", layer: layer.id, votes: 3, comment: "why?")
        let board = Board(
            title: "Extras",
            items: [
                Item(content: .shape(shape), meta: meta),
                Item(
                    content: .file(
                        FileCard(frame: shape.frame, asset: String(repeating: "a", count: 64), name: "a.zip"))),
                Item(content: .board(BoardCard(frame: shape.frame, board: UUID(), title: "Child"))),
                Item(content: .ink([]), meta: ItemMeta(votes: 1)),
            ],
            layers: [layer])
        let store = BoardStore(url: root)
        try await store.save(board)
        #expect(try await BoardStore(url: root).load() == board)
        #expect(board.visibleItems.count == 3)
        #expect(!board.isEditable(board.items[0]) && board.isEditable(board.items[1]))
    }

    @Test func hiddenAndLockedLayersAreNotPickedOrChanged() {
        let layers = [Layer(name: "Hidden", hidden: true), Layer(name: "Locked", locked: true)]
        let box = Item.Content.shape(Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 10, height: 10)))
        let editor = Editor(
            board: Board(
                title: "L", items: layers.map { Item(content: box, meta: ItemMeta(layer: $0.id)) }, layers: layers))
        #expect(editor.hit(Point(x: 5, y: 5), tolerance: 1)?.meta.layer == layers[1].id)
        editor.selectAll()
        #expect(editor.selection.isEmpty)
        editor.selection = Set(editor.board.items.map(\.id))
        editor.delete()
        #expect(editor.board.items.count == 2)
    }
}
