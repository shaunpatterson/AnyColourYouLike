import Foundation
import Testing

@testable import AnyColourCore

/// Changing the order, the frame and the lines of things without dragging.
@Suite struct OutlineOrderTests {
    private let f = FrameFixture()
    private var editor: Editor { f.editor }

    @Test func neighboursTradePlaces() {
        let ids = [f.note(20, 20), f.note(120, 20), f.note(20, 120)]
        #expect(!editor.canMove(ids[0], .earlier) && !editor.canMove(ids[2], .later))
        let before = editor.board
        #expect(editor.move(ids[0], .later))
        #expect(ids.map(f.corner) == [Point(x: 120, y: 20), Point(x: 20, y: 20), Point(x: 20, y: 120)])
        #expect(editor.move(ids[0], .later))
        #expect(ids.map(f.corner) == [Point(x: 20, y: 120), Point(x: 20, y: 20), Point(x: 120, y: 20)])
        #expect(!editor.move(ids[0], .later))
        editor.undo()
        editor.undo()
        #expect(editor.board == before, "one step for each")
    }

    @Test func biggerThingsDoNotEndUpOnOthers() {
        let small = f.note(20, 20, side: 40, color: .red)
        let big = f.note(80, 20, side: 120, color: .red)
        #expect(editor.move(big, .earlier))
        #expect(f.corner(big) == Point(x: 20, y: 20) && f.corner(small) == Point(x: 160, y: 20))
        // The next row does not have room for it, so what is below moves down.
        let low = [f.note(20, 200), f.note(80, 200), f.note(20, 260)]
        #expect(
            editor.move(low[0], .earlier)
                && editor.outline.siblings(in: f.frame) == [big, low[0], small, low[1], low[2]])
        #expect(editor.move(big, .later))
        #expect(editor.outline.siblings(in: f.frame) == [low[0], big, small, low[1], low[2]])
        let boxes = ([small, big] + low).map { f.box($0).insetBy(1) }
        for i in boxes.indices { for j in boxes[(i + 1)...].indices { #expect(!boxes[i].intersects(boxes[j])) } }
        #expect(([small, big] + low).allSatisfy { f.home($0) == f.frame })
    }

    /// Whatever the layout, moving a row either does just that or nothing at all.
    @Test func onlyTheTwoRowsTradePlacesOnAnyBoard() {
        var (moved, stuck) = (0, 0)
        for seed in 1...80 {
            var dice = Dice(seed)
            let lived = OutlineBoards.lived(&dice)
            for _ in 0..<6 {
                guard let row = lived.outline.rows.filter({ $0.kind != .line }).randomElement(using: &dice) else {
                    break
                }
                let step: ReadingStep = Bool.random(using: &dice) ? .earlier : .later
                let (before, order) = (lived.board, lived.outline.siblings(in: row.parent))
                let parents = Dictionary(uniqueKeysWithValues: lived.outline.rows.map { ($0.id, $0.parent) })
                guard lived.canMove(row.id, step) else {
                    #expect(!lived.move(row.id, step) && lived.board == before)
                    continue
                }
                guard lived.move(row.id, step) else {
                    stuck += 1
                    #expect(lived.board == before)
                    continue
                }
                moved += 1
                var wanted = order
                let i = order.firstIndex(of: row.id) ?? 0
                wanted.swapAt(i, i + step.rawValue)
                #expect(lived.outline.siblings(in: row.parent) == wanted, "seed \(seed)")
                #expect(
                    Dictionary(uniqueKeysWithValues: lived.outline.rows.map { ($0.id, $0.parent) }) == parents,
                    "seed \(seed): nothing changes frames")
                lived.undo()
                #expect(lived.board == before)
                lived.redo()
            }
        }
        #expect(moved > 200 && stuck * 50 < moved, "\(stuck) of \(moved) could not be done")
    }

    @Test func aRowGoesToAnotherFrameWhichMakesRoom() {
        let inside = [f.note(20, 20), f.note(20, 90)]
        let other = editor.addFrame(tableBox(600, 0, 100, 100))
        let full = f.note(620, 20)
        let line = editor.arrow(inside[0], inside[1])
        #expect(editor.frames(for: inside[0]) == [other] && editor.frames(for: line).isEmpty)
        #expect(editor.frames(for: other) == [f.frame])
        let before = editor.board
        editor.move(inside[0], toFrame: other)
        #expect(
            editor.outline.siblings(in: other) == [full, inside[0]]
                && editor.outline.siblings(in: f.frame) == [inside[1]])
        #expect(f.box(other).encloses(f.box(inside[0])) && f.corner(full) == Point(x: 620, y: 20))
        #expect(editor.outline.connections(of: inside[0]) == "leads to Sticky note", "still joined")
        editor.undo()
        #expect(editor.board == before, "one step")

        // A frame goes with what is in it, and never into itself.
        editor.move(other, toFrame: f.frame)
        #expect(f.home(other) == f.frame && f.home(full) == other && f.box(f.frame).encloses(f.box(other)))
        #expect(editor.frames(for: f.frame).isEmpty)
        #expect(editor.canTakeOut(full))
        editor.move(full, toFrame: nil)
        #expect(f.home(full) == nil && f.box(full).x >= f.box(f.frame).maxX)
        #expect(!editor.canTakeOut(full))
    }

    @Test func aGroupStaysTogetherAndLockedThingsStay() {
        let pair = [f.note(20, 20), f.note(90, 20)]
        editor.selection = Set(pair)
        editor.group()
        let other = editor.addFrame(tableBox(600, 0, 300, 300))
        editor.move(pair[0], toFrame: other)
        #expect(pair.allSatisfy { f.home($0) == other })
        #expect(f.corner(pair[1]) - f.corner(pair[0]) == Point(x: 70, y: 0))
        editor.selection = Set(pair)
        editor.setLocked(true)
        #expect(editor.frames(for: pair[0]).isEmpty && !editor.canTakeOut(pair[0]))
        let before = editor.board
        editor.move(pair[0], toFrame: f.frame)
        #expect(editor.board == before)
    }

    @Test func aFrameGrowsAwayFromItsNeighbor() {
        let ids = (0..<4).map { f.note(20 + Double($0 % 2) * 200, 20 + Double($0 / 2) * 150, side: 120, color: .red) }
        let below = editor.addFrame(tableBox(0, 340, 400, 300))
        let guest = f.note(700, 0, side: 120, color: .red)
        editor.move(guest, toFrame: f.frame)
        #expect(!f.box(f.frame).intersects(f.box(below)))
        #expect(editor.outline.siblings(in: f.frame) == ids + [guest])
    }

    @Test func linesAreDrawnAndLedElsewhereByName() throws {
        let controller = CanvasController(editor: editor)
        let (a, b, c) = (f.note(20, 20), f.note(120, 20), f.note(220, 20))
        let line = try #require(controller.connect(a, to: b))
        #expect(editor.outline.connections(of: a) == "leads to Sticky note")
        #expect(controller.targets(for: a).map(\.id) == [f.frame, c], "once is enough")
        #expect(controller.connect(a, to: b) == nil && controller.connect(a, to: a) == nil)
        #expect(controller.connect(line, to: c) == line)
        guard case .connector(let ends) = editor.item(line)?.content else { return }
        #expect(ends.end.item == c && ends.end.point == Point(x: 220, y: 45))
        editor.undo()
        editor.undo()
        #expect(editor.item(line) == nil)
        editor.addStroke(pen([.zero, Point(x: 5, y: 5)]))
        let ink = try #require(editor.board.items.last?.id)
        #expect(!controller.canConnect(ink) && controller.targets(for: ink).isEmpty)
    }

    @Test func newNotesAndFramesFindRoom() {
        let empty = Editor(board: Board(title: ""))
        let controller = CanvasController(editor: empty)
        let view = tableBox(0, 0, 1_000, 800)
        let frames = (0..<3).map { _ in controller.addFrame(in: view) }
        #expect(empty.outline.siblings(in: nil) == frames)
        empty.selection = [frames[1]]
        let notes = (0..<5).map { _ in controller.addNote(in: view) }
        #expect(empty.outline.siblings(in: frames[1]) == notes, "each comes after the last")
        empty.selection = []
        let loose = controller.addNote(in: view)
        #expect(empty.item(loose)?.meta.container == nil)
        let boxes = (frames + [loose]).compactMap { empty.item($0)?.frame }
        for i in boxes.indices { for j in boxes[(i + 1)...].indices { #expect(!boxes[i].intersects(boxes[j])) } }
    }
}
