import Foundation
import Testing

@testable import AnyColourCore

/// Which things Make Room moves.
struct RoomTests {
    private let r = RoomFixture()
    private var f: FrameFixture { r.f }

    // MARK: What moves

    @Test func whatIsBelowGoesDownAndOneUndoBringsItBack() {
        let (above, below, beside) = (f.note(0, 0), f.note(0, 100), f.note(200, 300))
        let before = r.editor.board
        r.down(130, from: 75)
        #expect([above, below, beside].map(f.corner) == [at(0, 0), at(0, 230), at(200, 430)])
        #expect(r.c.tool == .room, "ready to go on")
        r.editor.undo()
        #expect(r.editor.board == before)
        r.editor.redo()
        #expect(f.corner(below) == at(0, 230))
    }

    @Test func draggingAcrossMovesWhatIsToTheRight() {
        let (left, right) = (f.note(0, 0), f.note(100, 0))
        r.drag(at(75, 500), at(275, 510))
        #expect([left, right].map(f.corner) == [at(0, 0), at(300, 0)])
        #expect(r.c.roomLine?.way == .right)
    }

    @Test func attachedLinesFollowAndLooseEndsGoBySide() throws {
        let (a, b) = (f.note(0, 0), f.note(0, 200))
        let joining = r.editor.arrow(a, b)
        let down = r.editor.insert(
            .connector(Connector(start: .init(item: a, point: .zero), end: .init(point: at(25, 150)))))
        let up = r.editor.insert(
            .connector(Connector(start: .init(point: at(300, 60)), end: .init(item: b, point: .zero))))
        let loose = r.editor.insert(
            .connector(Connector(start: .init(point: at(400, 90)), end: .init(point: at(400, 190)))))
        r.down(100, from: 100)
        #expect(try r.line(joining).start.point == at(25, 50) && r.line(joining).end.point == at(25, 300))
        #expect(try r.line(joining).start.item == a && r.line(joining).end.item == b)
        #expect(try r.line(down).end.point == at(25, 250) && r.line(down).start.item == a)
        #expect(try r.line(up).start.point == at(300, 60) && r.line(up).end.item == b)
        #expect(f.box(loose) == tableBox(400, 190, 0, 100), "a line by itself is not stretched")
    }

    @Test func whatIsWrittenOnANoteGoesWithTheNote() {
        // The line cuts both notes. The writing on each is on the other side of it from the middle of the note.
        let (stays, goes) = (f.note(0, 0, side: 100, color: .yellow), f.note(200, 30, side: 100, color: .yellow))
        r.editor.addStroke(pen([at(10, 80), at(90, 80)]))
        r.editor.addStroke(pen([at(210, 40), at(290, 40)]))
        let writing = r.editor.board.items.filter(\.isInk).map(\.id)
        #expect(writing.map(f.home) == [stays, goes])
        let places = writing.map(f.box)
        r.down(50, from: 60)
        #expect(f.corner(stays) == at(0, 0) && f.corner(goes) == at(200, 80))
        #expect(writing.map(f.box) == [places[0], places[1].offsetBy(at(0, 50))])
        #expect(writing.map(f.home) == [stays, goes])
    }

    @Test func marksOnAPictureStayOnItButLeaveALockedBackground() {
        let picture = r.editor.insert(.picture(Picture(frame: tableBox(0, 0, 100, 100), asset: "a")))
        let mark = r.ink(at(10, 80), at(90, 80))
        let before = r.editor.board
        r.down(50, from: 60)
        #expect(r.editor.board == before && !r.c.editor.board.items.isEmpty)
        r.lock(picture)
        let place = f.box(mark)
        r.down(50, from: 60)
        #expect(f.corner(picture) == .zero && f.box(mark) == place.offsetBy(at(0, 50)))
    }

    @Test(arguments: [false, true])
    func anAnswerStaysUnderItsCover(isLocked: Bool) {
        let answer = f.note(0, 60)
        let cover = r.editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(-10, 0, 70, 120))))
        r.editor.selection = [cover]
        r.editor.setCover(true)
        if isLocked { r.lock(cover) }
        let before = r.editor.board
        r.down(50, from: 70)
        #expect(r.editor.board == before, "the middle of the cover is above the line")
        r.down(50, from: 40)
        #expect(f.corner(answer) == at(0, isLocked ? 60 : 110))
        #expect(f.corner(cover) == at(-10, isLocked ? 0 : 50))
    }

    @Test func groupsFramesAndTablesStayWhole() {
        let pair = [f.note(0, 0), f.note(60, 100)]
        r.group(pair[0], pair[1])
        let frame = r.editor.addFrame(tableBox(200, 0, 200, 170))
        let held = [f.note(220, 10), f.note(300, 110)]
        let table = r.editor.insert(.table(Table(frame: tableBox(500, 0, 200, 170), rows: 2, columns: 1)))
        let inCell = f.note(520, 100)
        r.editor.selection = [inCell]
        r.editor.put(in: CellAnchor(table: table, row: 0, column: 0))
        let all = pair + [frame] + held + [table, inCell]
        let places = all.map(f.corner)
        // Above all their middles, and then below them.
        r.down(40, from: 60)
        #expect(all.map(f.corner) == places.map { $0 + at(0, 40) })
        #expect(held.map(f.home) == [frame, frame])
        #expect(r.editor.item(inCell)?.meta.cell?.table == table)
        r.editor.undo()
        let before = r.editor.board
        r.down(40, from: 95)
        #expect(r.editor.board == before)
    }

    @Test func aKnowledgeMapStaysWholeAndOtherJoinedThingsNeedNot() {
        let c = r.c
        c.askForMap()
        if let request = c.mapRequest {
            c.answer(
                request, with: KnowledgeText("A -> B\nB -> C\nC -> D"), theme: .earth, biggerHubs: false,
                in: tableBox(0, 0, 10, 10))
        }
        let nodes = r.editor.board.items.filter { !$0.isConnector }.map(\.id)
        #expect(nodes.count == 4)
        let places = nodes.map(f.corner)
        let boxes = nodes.map(f.box)
        let area = boxes.dropFirst().reduce(boxes[0]) { $0.union($1) }
        let hangingOn = f.note(area.x, area.maxY + 500)
        r.editor.arrow(nodes[0], hangingOn)
        let corner = f.corner(hangingOn)
        let before = r.editor.board
        r.down(100, from: area.midY + 5)
        #expect(nodes.map(f.corner) == places && f.corner(hangingOn) == corner + at(0, 100))
        r.editor.undo()
        #expect(r.editor.board == before)
        r.down(100, from: area.midY - 5)
        #expect(nodes.map(f.corner) == places.map { $0 + at(0, 100) })
    }

    @Test(arguments: [false, true])
    func aSequenceDiagramStaysWhole(isPressedInside: Bool) throws {
        let (editor, frame) = try SequenceFixture.editor(SequenceFixture.login)
        let c = CanvasController(editor: editor)
        c.tool = .room
        let box = try #require(editor.item(frame)).frame
        let ids = editor.board.contents(of: [frame]).union([frame])
        let before = editor.board
        let x = isPressedInside ? box.midX : box.minX - 50
        func drag(from y: Double) {
            c.pointerDown(at: at(x, y), time: 0)
            c.pointerMoved(to: at(x, y + 200), time: 0)
            c.pointerUp(at: at(x, y + 200), time: 1)
        }
        drag(from: box.midY + 20)
        #expect(editor.board == before)
        drag(from: box.midY - 20)
        for item in before.items where ids.contains(item.id) {
            let now = try #require(editor.item(item.id)).frame
            #expect(abs(now.y - item.frame.y - 200) < 1e-6 && abs(now.x - item.frame.x) < 1e-6)
        }
    }

    @Test func lockedAndHiddenThingsStayWithAllThatBelongsToThem() {
        let locked = f.note(0, 100)
        let pair = [f.note(100, 100), f.note(100, 200)]
        r.group(pair[0], pair[1])
        r.editor.change { board in
            for i in board.items.indices where board.items[i].id == pair[1] { board.items[i].locked = true }
        }
        r.lock(locked)
        let onLayer = f.note(200, 100)
        let layer = Layer(name: "Fixed", locked: true)
        let hidden = f.note(300, 100)
        let away = Layer(name: "Away", hidden: true)
        r.editor.change { board in
            board.layers = [layer, away]
            for i in board.items.indices {
                if board.items[i].id == onLayer { board.items[i].meta.layer = layer.id }
                if board.items[i].id == hidden { board.items[i].meta.layer = away.id }
            }
        }
        let free = f.note(400, 100)
        let all = [locked, onLayer, hidden] + pair
        let places = all.map(f.corner)
        r.down(80, from: 50)
        #expect(all.map(f.corner) == places && f.corner(free) == at(400, 180))
        #expect(r.c.roomPlan?.boxes.count == 1 && r.c.roomPlan?.lockedBoxes.count == 3, "what is hidden is not told")
    }
}
