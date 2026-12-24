import Foundation
import Testing

@testable import AnyColourCore

/// Notes that several people work on, and boards from other versions of the app and from strangers.
@Suite struct NoteSharingTests {
    private let note = Item(content: .sticky(Sticky(frame: tableBox(0, 0, 200, 200))))

    private func pair() throws -> (Replica, Replica) {
        let a = Replica(sharing: Board(title: "t", items: [note]))
        return (a, try Replica(joining: a))
    }

    private func write(_ editor: Editor, _ y: Double) {
        let corner = editor.item(note.id)?.frame ?? tableBox(0, 0, 0, 0)
        editor.addStroke(inkLine(corner.x + 40, corner.y + y, to: corner.x + 100, corner.y + y))
    }

    private func move(_ editor: Editor, by x: Double, _ y: Double) {
        editor.selection = [note.id]
        editor.move(by: Point(x: x, y: y))
    }

    /// Where each stroke begins, from the corner of the note.
    private func starts(_ board: Board) -> [Point] {
        let corner = board.items.first(where: \.isNote)?.frame ?? tableBox(0, 0, 0, 0)
        return board.items.flatMap(\.strokes).compactMap(\.boardPoints.first).map {
            $0 - Point(x: corner.x, y: corner.y)
        }
        .sorted { $0.y < $1.y }
    }

    @Test func oneWritesWhileTheOtherMovesTheNote() throws {
        var (a, b) = try pair()
        try b.receive(a.edit { write($0, 20) })
        // Before either hears of the other: a stroke in a drawing that is already there, and the note elsewhere.
        let writing = a.edit { editor in
            write(editor, 40)
            write(editor, 60)
        }
        let moving = b.edit { editor in
            move(editor, by: 300, 10)
            move(editor, by: 50, 0)
        }
        try a.receive(moving)
        try b.receive(writing)
        #expect(a.shared == b.shared)
        #expect(starts(a.shared) == [20, 40, 60].map { Point(x: 40, y: $0) })
        // And on from there, turned as well.
        let turn = a.edit { editor in
            editor.selection = [note.id]
            editor.rotate(by: .pi)
        }
        let more = b.edit { write($0, 80) }
        try b.receive(turn)
        try a.receive(more)
        #expect(a.shared == b.shared && a.shared.items.allSatisfy { !$0.isInk || $0.meta.container == note.id })
        try b.receive(a.edit { $0.resetRotation() })
        #expect(a.shared == b.shared)
        let there = starts(b.shared)
        #expect(there.count == 4 && zip(there, [20, 40, 60, 80]).allSatisfy { isNear($0, Point(x: 40, y: $1)) })
    }

    @Test func writingOnANoteThatIsBeingDeletedStaysOnTheBoard() throws {
        var (a, b) = try pair()
        try b.receive(a.edit { write($0, 20) })
        let writing = a.edit { write($0, 40) }
        let deletion = b.edit { editor in
            editor.selection = [note.id]
            editor.delete()
        }
        try a.receive(deletion)
        try b.receive(writing)
        #expect(a.shared == b.shared && a.shared.items.count == 1)
        let left = try #require(a.shared.items.first)
        #expect(left.meta.container == nil && left.strokes.count == 1)
        #expect(left.strokes[0].boardPoints[0] == Point(x: 40, y: 40) && left.strokes[0].onNote == nil)
        try a.receive(b.edit { $0.undo() })
        // As a session does when what it shows was not what everybody had agreed on.
        try b.receive(CollaborationState())
        #expect(a.shared == b.shared && starts(a.shared) == [20, 40].map { Point(x: 40, y: $0) })
    }

    @Test func oneDragsWhileTheOthersWritingArrives() throws {
        var (a, b) = try pair()
        _ = a.edit { editor in
            editor.selection = [note.id]
            editor.beginTransaction()
        }
        for step in 1...4 {
            let moved = a.edit { $0.move(by: Point(x: 30, y: 0)) }
            let written = b.edit { write($0, Double(step) * 20) }
            try a.receive(written)
            try b.receive(moved)
        }
        let done = a.edit { $0.endTransaction() }
        try b.receive(done)
        #expect(a.shared == b.shared && starts(a.shared) == [20, 40, 60, 80].map { Point(x: 40, y: $0) })
        // Undoing the drag puts the note back, and what the other wrote meanwhile comes with it.
        try b.receive(a.edit { $0.undo() })
        #expect(b.shared.items.first?.frame.x == 0 && a.shared == b.shared)
        #expect(starts(a.shared) == [20, 40, 60, 80].map { Point(x: 40, y: $0) })
    }

    @Test func anOlderVersionShowsItInPlaceAndMovesTheNoteAlone() {
        let editor = Editor(board: Board(title: "t", items: [note]))
        move(editor, by: 300, 0)
        write(editor, 40)
        // What the older version understands: strokes without the place of their note.
        var board = editor.board
        #expect(board.items[1].strokes[0].boardPoints[0] == Point(x: 340, y: 40), "in place without knowing why")
        // It finds no frame of that name, and lets go of the writing with the first change.
        board.items[1].meta.container = nil
        board.items[1].content = .ink(
            board.items[1].strokes.map { stroke in
                var plain = stroke
                plain.onNote = nil
                return plain
            })
        board.items[0].frame.x = 0
        let back = Editor(board: board)
        move(back, by: 0, 10)
        #expect(back.board.items[1].strokes[0].boardPoints[0] == Point(x: 340, y: 40))
    }

    @Test func aStrokeThatDoesNotSayWhereItsNoteWasIsWhereItBelongs() throws {
        let stroke = inkLine(20, 20, to: 60, 20)
        let json = try JSONEncoder().encode(stroke)
        var fields = try #require(JSONSerialization.jsonObject(with: json) as? [String: Any])
        #expect(fields["onNote"] == nil, "nothing is stored for writing on the board")
        for strange: Any in [[1, 2], "x", [1, 2, "y"], ["corner": 1], [Any](), NSNull(), [[1], [2], [3]]] {
            fields["onNote"] = strange
            let read = try JSONDecoder().decode(Stroke.self, from: JSONSerialization.data(withJSONObject: fields))
            #expect(read == stroke)
        }
        fields["onNote"] = [1.5, -2, 0.25]
        let read = try JSONDecoder().decode(Stroke.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(try JSONDecoder().decode(Stroke.self, from: JSONEncoder().encode(read)) == read && read != stroke)
        var item = Item(content: .ink([stroke]))
        item.meta.container = note.id
        let editor = Editor(board: Board(title: "", items: [item, note]))
        move(editor, by: 100, 0)
        #expect(editor.board.items.map(\.id) == [note.id, item.id], "in front of its note")
        #expect(editor.board.items[1].strokes[0].boardPoints[0] == Point(x: 20, y: 20))
        move(editor, by: 100, 0)
        #expect(editor.board.items[1].strokes[0].boardPoints[0] == Point(x: 120, y: 20))
    }

    @Test(arguments: [1e9, -9e9, 3e5]) func aStrokeIsNotThrownWhereNobodyCouldReadItAgain(far: Double) throws {
        var stroke = inkLine(20, 20, to: 60, 20)
        let place = "[\(far), 0, 2]"
        stroke.onNote = try JSONDecoder().decode(NotePlace.self, from: Data(place.utf8))
        var ink = Item(content: .ink([stroke]))
        ink.meta.container = note.id
        // Nor held by what cannot hold it.
        var words = Item(content: .text(TextBox(frame: tableBox(0, 0, 9, 9))))
        words.meta.container = note.id
        var board = Board(title: "", items: [note, ink, words])
        Editor.followUp(&board, from: BoardIndex([]))
        #expect(CollaborationCheck.isSafe(board.items[1]) && board.items[2].meta.container == nil)
        let once = board
        Editor.followUp(&board, from: BoardIndex([]))
        #expect(board == once)
    }
}
