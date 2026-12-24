import Foundation
import Testing

@testable import AnyColourCore

/// What becomes of frames that arrive from files and from other people.
@Suite struct FrameSettlingTests {
    private func settled(_ items: [Item]) -> Board {
        let editor = Editor(board: Board(title: ""))
        editor.integrate(Board(id: editor.board.id, title: "", items: items))
        var again = editor.board
        Editor.followUp(&again, from: BoardIndex([]))
        #expect(again == editor.board, "settling twice changes nothing")
        #expect(Set(editor.board.items.map(\.id)) == Set(items.map(\.id)), "nothing is lost")
        return editor.board
    }

    private func home(_ id: UUID, on board: Board) -> UUID? {
        board.items.first { $0.id == id }?.meta.container
    }

    @Test func aLineThatComesLooseOutsideItsFrameLeavesIt() {
        let (frame, note) = (UUID(), UUID())
        let held = Item(id: note, content: .sticky(Sticky(frame: tableBox(900, 900, 50, 50))))
        var line = Item(
            content: .connector(
                Connector(start: .init(item: note, point: .zero), end: .init(point: Point(x: 800, y: 800)))))
        line.meta.container = frame
        let editor = Editor(board: settled([strangeFrame(frame, tableBox(0, 0, 100, 100), in: nil), held, line]))
        #expect(home(line.id, on: editor.board) == frame)
        editor.selection = [note]
        editor.delete()
        #expect(home(line.id, on: editor.board) == nil)
    }

    @Test func framesThatHoldEachOtherAreLetGo() {
        let ids = (0..<5).map { _ in UUID() }
        let box = tableBox(0, 0, 100, 100)
        // Three in a ring, one that holds itself, and one that merely sits in the ring.
        let items = [
            strangeFrame(ids[0], box, in: ids[1]), strangeFrame(ids[1], box, in: ids[2]),
            strangeFrame(ids[2], box, in: ids[0]), strangeFrame(ids[3], box, in: ids[3]),
            strangeFrame(ids[4], box, in: ids[0]),
        ]
        for rotated in items.indices {
            let board = settled(Array(items[rotated...] + items[..<rotated]))
            for id in ids[..<4] { #expect(home(id, on: board) == nil) }
            #expect(home(ids[4], on: board) == ids[0], "whatever the order in the file")
        }
    }

    @Test func aDeepNestInTheWrongOrderSettles() {
        let ids = (0..<2_000).map { _ in UUID() }
        let items = ids.indices.map { i in
            strangeFrame(ids[i], tableBox(0, 0, 100, 100), in: i + 1 < ids.count ? ids[i + 1] : nil)
        }
        let board = settled(items)
        #expect(board.items.map(\.id) == ids.reversed())
        #expect(board.contents(of: [ids[1_999]]).count == 1_999)
    }

    @Test func membershipsThatMakeNoSenseAreDropped() {
        let (frame, plain) = (UUID(), UUID())
        let inside = tableBox(10, 10, 20, 20)
        var turned = strangeFrame(frame, tableBox(0, 0, 100, 100), in: nil)
        turned.rotation = 1
        let star = Item(id: plain, content: .shape(Shape(kind: .star, frame: tableBox(0, 0, 100, 100))))
        let notes = [
            heldNote(inside, in: frame), heldNote(inside, in: UUID()), heldNote(inside, in: plain),
            heldNote(tableBox(500, 500, 20, 20), in: frame), heldNote(tableBox(.nan, 0, 5, 5), in: frame),
        ]
        let editor = Editor(board: Board(title: ""))
        editor.integrate(Board(title: "", items: notes + [star, turned]))
        #expect(notes.map { home($0.id, on: editor.board) } == [frame, nil, nil, nil, nil])
        #expect(editor.item(frame)?.rotation == 0)
        #expect(editor.board.items.map(\.id).suffix(2) == [frame, notes[0].id], "in front of its frame")
    }

    @Test func removingFramesFromADamagedBoardEnds() {
        let (a, b) = (UUID(), UUID())
        let box = tableBox(0, 0, 100, 100)
        let editor = Editor(board: Board(title: "", items: [strangeFrame(a, box, in: b), strangeFrame(b, box, in: a)]))
        editor.selection = [a, b]
        editor.move(by: Point(x: 5, y: 0))
        #expect(editor.board.items.map(\.frame.x) == [5, 5])
        let other = Editor(board: Board(title: "", items: [strangeFrame(a, box, in: b), strangeFrame(b, box, in: a)]))
        other.selection = [a, b]
        other.removeFrames()
        #expect(other.board.items.isEmpty)
    }

    @Test func twoPeopleWorkingOnOneFrameEndUpWithTheSameBoard() throws {
        let f = FrameFixture()
        let note = f.note(100, 100)
        let second = f.editor.addFrame(tableBox(1_000, 0, 200, 200))
        var host = Replica(sharing: f.editor.board)
        var guest = try Replica(joining: host)
        // One moves the frame away while the other puts something into it, where it was.
        var added = UUID()
        let mine = host.edit { editor in
            editor.selection = [f.frame]
            editor.move(by: Point(x: 0, y: 2_000))
        }
        let theirs = guest.edit { editor in
            added = editor.insert(.sticky(Sticky(frame: tableBox(200, 100, 50, 50))))
        }
        #expect(guest.editor.item(added)?.meta.container == f.frame)
        try host.receive(theirs)
        try guest.receive(mine)
        #expect(host.shared == guest.shared)
        #expect(host.editor.item(note)?.meta.container == f.frame && host.editor.item(note)?.frame.y == 2_100)
        #expect(host.editor.item(added)?.meta.container == nil, "left behind")

        // Each puts one frame into the other.
        let one = host.edit { editor in
            editor.change { board in
                for i in board.items.indices where board.items[i].id == second {
                    board.items[i].meta.container = f.frame
                    board.items[i].frame = tableBox(10, 2_010, 100, 100)
                }
            }
        }
        let other = guest.edit { editor in
            editor.selection = [f.frame]
            editor.resize(to: tableBox(1_050, 50, 60, 60))
        }
        #expect(host.editor.item(second)?.meta.container == f.frame)
        #expect(guest.editor.item(f.frame)?.meta.container == second)
        try host.receive(other)
        try guest.receive(one)
        #expect(host.shared == guest.shared)
        #expect(host.editor.board.items.filter(\.isContainer).allSatisfy { $0.meta.container == nil })
        for replica in [host, guest] {
            let before = replica.editor.board
            replica.editor.integrate(before)
            #expect(replica.editor.board == before)
        }
    }

    @Test func deletingAFrameWhileSomeoneFillsItKeepsTheirNote() throws {
        let f = FrameFixture()
        f.note(100, 100)
        var host = Replica(sharing: f.editor.board)
        var guest = try Replica(joining: host)
        let mine = host.edit { editor in
            editor.selection = [f.frame]
            editor.delete()
        }
        let theirs = guest.edit { $0.insert(.sticky(Sticky(frame: tableBox(200, 100, 50, 50), text: "new"))) }
        try host.receive(theirs)
        try guest.receive(mine)
        #expect(host.shared == guest.shared)
        #expect(host.editor.board.items.map(\.text) == ["new"])
        #expect(host.editor.board.items.first?.meta.container == nil)
    }

    @Test func framesAreSavedAndOlderFilesStillOpen() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "frames-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let f = FrameFixture()
        f.note(100, 100)
        try await BoardStore(url: folder).save(f.editor.board)
        let loaded = try await BoardStore(url: folder).load()
        #expect(loaded == f.editor.board)
        let old =
            #"{"kind":"star","frame":{"x":0,"y":0,"width":1,"height":1},"lineWidth":1,"text":"","textStyle":"#
            + #"{"size":1,"bold":false,"italic":false,"alignment":"center","list":"plain","#
            + #""color":{"r":0,"g":0,"b":0,"a":1}}}"#
        #expect(try JSONDecoder().decode(Shape.self, from: Data(old.utf8)).container == nil)
    }
}
