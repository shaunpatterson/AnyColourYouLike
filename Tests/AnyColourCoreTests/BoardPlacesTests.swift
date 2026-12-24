import Foundation
import Testing

@testable import AnyColourCore

struct BoardPlacesTests {
    private func leave(_ places: inout BoardPlaces, _ board: Board, _ viewport: Viewport) {
        places.leave(board.id, viewport, viewWidth: 800, viewHeight: 600)
    }

    @Test func theSameMiddleAndZoomInAnyWindow() throws {
        let board = Board(title: "t", items: [Item(content: sharedBox(1_000, "a"))])
        var places = BoardPlaces()
        #expect(places.viewport(for: board, viewWidth: 800, viewHeight: 600) == nil)
        leave(&places, board, Viewport(origin: Point(x: 900, y: -100), zoom: 2))
        #expect(
            places.viewport(for: board, viewWidth: 800, viewHeight: 600)
                == Viewport(origin: Point(x: 900, y: -100), zoom: 2))
        let narrow = try #require(places.viewport(for: board, viewWidth: 400, viewHeight: 1_000))
        #expect(narrow.toBoard(Point(x: 200, y: 500)) == Point(x: 1_100, y: 50) && narrow.zoom == 2)
        let kept = try JSONDecoder().decode(BoardPlaces.self, from: JSONEncoder().encode(places))
        #expect(kept == places)
        places.forget(board.id)
        #expect(places.viewport(for: board, viewWidth: 800, viewHeight: 600) == nil)
    }

    @Test func aBoardThatShrankElsewhereDoesNotOpenOnEmptySpace() {
        var board = Board(title: "t", items: [Item(content: sharedBox(0, "a")), Item(content: sharedBox(9_000, "b"))])
        var places = BoardPlaces()
        leave(&places, board, Viewport(origin: Point(x: 8_800, y: -200)))
        #expect(places.viewport(for: board, viewWidth: 800, viewHeight: 600) != nil)
        board.items.removeLast()
        #expect(places.viewport(for: board, viewWidth: 800, viewHeight: 600) == nil)
    }

    @Test func onlyTheLatestAreKept() {
        var places = BoardPlaces()
        let boards = (0..<1_001).map { Board(title: "\($0)", items: [Item(content: sharedBox(0, "a"))]) }
        for board in boards { leave(&places, board, Viewport()) }
        #expect(places.viewport(for: boards[0], viewWidth: 800, viewHeight: 600) == nil)
        #expect(places.viewport(for: boards[1], viewWidth: 800, viewHeight: 600) != nil)
    }

    /// Files with enormous numbers in them are taken for damaged.
    @Test func aPlaceFarBeyondEverythingDoesNotLoseTheOthers() throws {
        let board = Board(title: "t", items: [Item(content: sharedBox(0, "a"))])
        var places = BoardPlaces()
        leave(&places, board, Viewport())
        leave(&places, Board(title: "far"), Viewport(origin: Point(x: 1e12, y: 0)))
        let read = try #require(KeptFile.read(BoardPlaces.self, from: try JSONEncoder().encode(places)))
        #expect(read.viewport(for: board, viewWidth: 800, viewHeight: 600) == Viewport())
    }

    @Test func aDamagedCountDoesNotLoseThePlacesLater() throws {
        let board = Board(title: "t", items: [Item(content: sharedBox(0, "a"))])
        var places = BoardPlaces()
        leave(&places, board, Viewport())
        let text = try #require(String(bytes: try JSONEncoder().encode(places), encoding: .utf8))
        let odd = text.replacingOccurrences(of: "\"turn\":1", with: "\"turn\":9999999999")
        places = try #require(KeptFile.read(BoardPlaces.self, from: Data(odd.utf8)))
        leave(&places, Board(title: "other"), Viewport())
        #expect(KeptFile.read(BoardPlaces.self, from: try JSONEncoder().encode(places)) == places)
    }

    @Test func damagedPlacesAreNotGoneTo() throws {
        let board = Board(title: "t", items: [Item(content: sharedBox(0, "a"))])
        var places = BoardPlaces()
        leave(&places, board, Viewport())
        let text = String(bytes: try JSONEncoder().encode(places), encoding: .utf8) ?? ""
        let odd = text.replacingOccurrences(of: "\"zoom\":1", with: "\"zoom\":0")
        #expect(odd != text)
        let read = try JSONDecoder().decode(BoardPlaces.self, from: Data(odd.utf8))
        #expect(read.viewport(for: board, viewWidth: 800, viewHeight: 600) == nil)
        leave(&places, board, Viewport(origin: Point(x: .nan, y: 0)))
        #expect(places.viewport(for: board, viewWidth: 800, viewHeight: 600) == Viewport())
    }
}
