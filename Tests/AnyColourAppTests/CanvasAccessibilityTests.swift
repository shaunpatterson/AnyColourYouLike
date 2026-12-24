import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourUI

@MainActor
struct CanvasAccessibilityTests {
    private let size = CGSize(width: 800, height: 600)

    private func controller(_ items: [Item], layers: [Layer] = []) -> CanvasController {
        CanvasController(editor: Editor(board: Board(title: "A11y", items: items, layers: layers)))
    }

    private func note(_ text: String, x: Double, y: Double, meta: ItemMeta = ItemMeta()) -> Item {
        Item(content: .sticky(Sticky(frame: Rect(x: x, y: y, width: 100, height: 80), text: text)), meta: meta)
    }

    @Test func labelsSayKindTextAndState() {
        var table = Table(frame: Rect(x: 0, y: 400, width: 200, height: 80), rows: 1, columns: 2)
        table.cells = ["Who", "When"]
        var locked = note("Ship it\nFriday", x: 0, y: 0, meta: ItemMeta(votes: 2, comment: "soon"))
        locked.locked = true
        let line = Connector(start: .init(point: Point(x: 0, y: 200)), end: .init(point: Point(x: 90, y: 200)))
        let board = controller([
            locked, Item(content: .connector(line)),
            Item(content: .shape(Shape(kind: .roundedRectangle, frame: Rect(x: 0, y: 300, width: 50, height: 50)))),
            Item(content: .table(table)),
        ])
        #expect(
            CanvasElement.list(board, size: size, words: [:]).map(\.label) == [
                "Sticky note, Ship it, Friday, locked, 2 votes, comment: soon", "Line", "Rounded Rectangle",
                "Table, 1 rows, 2 columns, Who, When",
            ])
    }

    @Test func aNoteIsReadWithWhatIsWrittenOnIt() {
        let stroke = Stroke(
            inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
            points: [20.0, 60].map {
                StrokePoint(
                    x: $0, y: 50, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                    secondaryScale: 1, threshold: 0)
            })
        let c = controller([note("Shop", x: 0, y: 0)])
        let id = c.editor.board.items[0].id
        c.editor.addStroke(stroke)
        #expect(
            CanvasElement.list(c, size: size, words: [id: "buy milk"]).map(\.label) == ["Sticky note, Shop, buy milk"])
        c.editor.setText("", of: id)
        #expect(CanvasElement.list(c, size: size, words: [id: "buy milk"]).map(\.label) == ["Sticky note, buy milk"])
        c.editor.selection = [id]
        c.editor.coverSelection()
        #expect(CanvasElement.list(c, size: size, words: [id: "buy milk"]).map(\.label) == ["Cover, closed"])
    }

    @Test func voiceOverMeetsACoverButNotTheAnswerUnderIt() throws {
        let c = controller([note("Paris", x: 20, y: 20), note("It is Paris, of course", x: 60, y: 60)])
        c.editor.select(c.editor.board.items[0].id)
        c.editor.coverSelection()
        func heard() -> [String] { CanvasElement.list(c, size: size, words: [:]).map(\.label) }
        #expect(heard() == ["Cover, closed", "Sticky note, partly covered"])
        let cover = try #require(CanvasElement.list(c, size: size, words: [:]).first)
        #expect(cover.actions.first?.name == "Reveal")
        c.perform(try #require(cover.actions.first), on: cover.id)
        #expect(heard() == ["Cover, open", "Sticky note, Paris", "Sticky note, It is Paris, of course"])
    }

    @Test func readingOrderIsTopToBottomThenLeftToRightNotStackingOrder() {
        let board = controller([note("low", x: 0, y: 300), note("right", x: 300, y: 10), note("left", x: 0, y: 10)])
        let order = CanvasElement.list(board, size: size, words: [:]).map(\.label)
        #expect(order == ["Sticky note, left", "Sticky note, right", "Sticky note, low"])
    }

    @Test func framesFollowPanZoomAndRotation() throws {
        var turned = note("a", x: 100, y: 100)
        turned.rotation = .pi / 2
        let board = controller([turned])
        board.viewport = Viewport(origin: Point(x: 50, y: 20), zoom: 2)
        let frame = try #require(CanvasElement.list(board, size: size, words: [:]).first).frame
        // A 100x80 note turned a quarter is 80x100 about (150, 140).
        #expect(abs(frame.x - 120) < 0.001 && abs(frame.y - 140) < 0.001)
        #expect(abs(frame.width - 160) < 0.001 && abs(frame.height - 200) < 0.001)
    }

    @Test func offScreenAndHiddenItemsAreNotExposedAndPartOnesAreCut() {
        let hidden = Layer(name: "Secret", hidden: true)
        let board = controller(
            [
                note("off", x: 900, y: 0), note("above", x: 0, y: -80), note("edge", x: -50, y: 0),
                note("hidden", x: 200, y: 200, meta: ItemMeta(layer: hidden.id)),
            ], layers: [hidden])
        let elements = CanvasElement.list(board, size: size, words: [:])
        #expect(elements.map(\.label) == ["Sticky note, edge"])
        #expect(elements.first?.frame == Rect(x: 0, y: 0, width: 50, height: 80))
    }

    @Test func aFlatLineIsStillBigEnoughToTouch() {
        let line = Connector(
            start: .init(point: Point(x: 100, y: 100)), end: .init(point: Point(x: 200, y: 100), arrow: true))
        let element = CanvasElement.list(controller([Item(content: .connector(line))]), size: size, words: [:]).first
        #expect(element?.label == "Arrow")
        #expect(element?.frame == Rect(x: 100, y: 88, width: 100, height: 24))
    }

    @Test func activatingSelectsFromAnyToolAndEditingOpensTheText() {
        let item = note("a", x: 0, y: 0)
        let board = controller([item])
        board.tool = .pen
        #expect(board.activate(item.id))
        #expect(board.tool == .select && board.editor.selection == [item.id])
        #expect(CanvasElement.list(board, size: size, words: [:]).first?.selected == true)
        #expect(board.perform(.editText, on: item.id))
        #expect(board.editingItem == item.id)
    }

    @Test func movingDuplicatingAndDeletingChangeOnlyThatItem() {
        let item = note("a", x: 100, y: 100)
        let other = note("b", x: 400, y: 100)
        let board = controller([item, other])
        board.editor.selectAll()
        for action in [CanvasElement.Action.moveRight, .moveRight, .moveDown, .moveLeft, .moveUp] {
            #expect(board.perform(action, on: item.id))
        }
        #expect(board.editor.item(item.id)?.frame == Rect(x: 110, y: 100, width: 100, height: 80))
        #expect(board.editor.item(other.id) == other)
        #expect(board.perform(.duplicate, on: item.id))
        #expect(board.editor.board.items.map(\.text) == ["a", "b", "a"])
        #expect(board.perform(.delete, on: item.id))
        #expect(board.editor.board.items.map(\.text) == ["b", "a"])
        #expect(!board.perform(.delete, on: item.id), "a stale element does nothing")
        #expect(!board.activate(item.id))
    }

    @Test func lockedItemsOfferOnlyDuplicateAndPicturesHaveNoTextToEdit() {
        let layer = Layer(name: "Base", locked: true)
        let item = note("a", x: 0, y: 0, meta: ItemMeta(layer: layer.id))
        let picture = Item(content: .picture(Picture(frame: Rect(x: 0, y: 200, width: 40, height: 40), asset: "p")))
        let board = controller([item, picture], layers: [layer])
        let elements = CanvasElement.list(board, size: size, words: [:])
        #expect(elements.first?.actions == [.duplicate])
        #expect(elements.last?.actions == [.delete, .duplicate, .moveUp, .moveDown, .moveLeft, .moveRight])
        #expect(!board.perform(.delete, on: item.id))
        #expect(!board.perform(.moveUp, on: item.id))
        #expect(board.editor.board.items.first == item)
    }

    @Test func elementsKeepTheirIdentityAcrossChanges() {
        final class Node { var label = "" }
        let item = note("a", x: 0, y: 0)
        let board = controller([item])
        let cache = CanvasElementCache<Node>()
        func nodes() -> [Node] {
            cache.nodes(board, size: size, words: [:], make: { Node() }, update: { $0.label = $1.label })
        }
        let first = nodes()
        board.editor.setText("renamed", of: item.id)
        let second = nodes()
        #expect(first.first === second.first)
        #expect(second.map(\.label) == ["Sticky note, renamed"])
        board.viewport.pan(by: Point(x: -5_000, y: 0))
        #expect(nodes().isEmpty)
    }
}
