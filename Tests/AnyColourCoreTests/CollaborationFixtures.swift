import Foundation
import Testing

@testable import AnyColourCore

/// One participant without any connection: changes are carried over by hand.
struct Replica {
    var document: CollaborationDocument
    let editor: Editor
    private var base: Board

    init(sharing board: Board) {
        document = CollaborationDocument(sharing: board)
        editor = Editor(board: board)
        base = board
    }

    init(joining host: Self) throws {
        var replica = CollaborationDocument()
        replica.merge(try overTheWire(host.document.state))
        let board = replica.board(keeping: Board(title: ""))
        (document, editor, base) = (replica, Editor(board: board), board)
    }

    /// One participant without any connection: changes are carried over by hand.
    @discardableResult
    mutating func edit(_ body: (Editor) -> Void) -> CollaborationState {
        body(editor)
        let changes = document.record(from: base, to: editor.board)
        base = editor.board
        return changes ?? CollaborationState()
    }

    mutating func receive(_ changes: CollaborationState) throws {
        edit { _ in }
        document.merge(try overTheWire(changes))
        editor.integrate(document.board(keeping: editor.board))
        base = editor.board
    }

    /// Everything that has to be the same everywhere; the board's identifier is each device's own.
    var shared: Board {
        var board = editor.board
        board.id = UUID(uuid: UUID_NULL)
        return board
    }
}

func overTheWire(_ changes: CollaborationState) throws -> CollaborationState {
    let data = try CollaborationMessage.changes(changes).encoded()
    guard case .changes(let received) = CollaborationMessage(data) else {
        throw CocoaError(.coderReadCorrupt)
    }
    return received
}

func sharedBox(_ x: Double, _ name: String) -> Item.Content {
    .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: 0, width: 50, height: 50), text: name))
}

func sharedStroke(_ y: Double, seed: UInt32) -> Stroke {
    let points = [0.0, 40].map { x in
        StrokePoint(
            x: x, y: y, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    return Stroke(
        inkType: "com.apple.ink.pen", color: .black, createdAt: 1_700_000_000, randomSeed: seed,
        points: points)
}

func sharedTexts(_ board: Board) -> [String] { board.items.map(\.text) }

func sharedSeeds(_ board: Board) -> [UInt32] {
    board.items.flatMap { item -> [UInt32] in
        guard case .ink(let strokes) = item.content else { return [] }
        return strokes.map(\.randomSeed)
    }
}

func sharedShapes(_ names: [String]) -> Board {
    Board(title: "t", items: names.enumerated().map { Item(content: sharedBox(Double($0.offset) * 100, $0.element)) })
}

struct ShuffleGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
