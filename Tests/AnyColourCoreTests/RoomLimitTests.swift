import Foundation
import Testing

@testable import AnyColourCore

/// How far Make Room goes.
struct RoomLimitTests {
    private let r = RoomFixture()
    private var f: FrameFixture { r.f }

    // MARK: Pages

    @Test func onAPageOnlyWhatIsOnItMovesAndNothingFallsOff() {
        let (first, second) = (r.page(at: at(0, 0)), r.page(at: at(0, 900)))
        let top = f.note(100, 100)
        let bottom = f.note(100, 600)
        let next = f.note(100, 1_000)
        let beside = f.note(1_000, 600)
        #expect([top, bottom, next].map(f.home) == [first, first, second])
        r.drag(at(300, 400), at(300, 2_000))
        #expect(abs(f.box(bottom).maxY - PaperSize.a4.height) < 1e-6 && f.home(bottom) == first)
        #expect(r.c.roomStop == .pageEdge && r.c.roomPage?.id == first)
        #expect(f.corner(top) == at(100, 100) && f.corner(next) == at(100, 1_000) && f.corner(beside) == at(1_000, 600))
        #expect(f.box(first) == PaperSize.a4.rect(sideways: false), "paper has a size of its own")
        r.editor.undo()
        #expect(f.corner(bottom) == at(100, 600))
        // With nothing above in the way, the top of the page stops it.
        r.drag(at(300, 50), at(300, -900))
        #expect(f.corner(top) == at(100, 0) && r.c.roomStop == .pageEdge)
        // From beside the pages they go whole.
        r.editor.undo()
        r.down(100, from: 880)
        #expect(f.corner(second) == at(0, 1_000) && f.corner(next) == at(100, 1_100) && f.corner(first) == .zero)
    }

    @Test func aFullPageHasNoRoomToMake() {
        let first = r.page(at: .zero)
        let note = f.note(100, PaperSize.a4.height - 50)
        r.editor.selection = []
        let before = r.editor.board
        r.drag(at(300, 400), at(300, 600))
        #expect(r.editor.board == before && r.c.roomStop == .pageEdge && f.home(note) == first)
    }

    @Test func nothingLeavesAPageThatIsFurtherDown() {
        _ = r.page(at: at(0, 2_000))
        let (top, low) = (f.note(100, 2_300), f.note(300, 2_500))
        r.drag(at(200, 2_200), at(200, 9_000))
        #expect(abs(f.box(low).maxY - 2_000 - PaperSize.a4.height) < 1e-6 && f.corner(low).y - f.corner(top).y == 200)
        r.editor.undo()
        r.drag(at(200, 2_200), at(200, -9_000))
        #expect(f.corner(top) == at(100, 2_000) && f.corner(low) == at(300, 2_200) && r.c.roomStop == .pageEdge)
        for _ in 0..<40 { r.c.makeRoom(closing: true) }
        #expect(f.corner(top) == at(100, 2_000))
        for _ in 0..<40 { r.c.makeRoom(closing: false) }
        #expect(abs(f.box(low).maxY - 2_000 - PaperSize.a4.height) < 1e-6)
    }

    @Test(arguments: [(PaperSize.a4 as PaperSize?, nil as Ruling?, true), (nil, .lined, true), (nil, nil, false)])
    func onlyPaperKeepsItsSize(paper: PaperSize?, ruling: Ruling?, isPage: Bool) {
        let frame =
            paper.map { r.editor.addPage($0, sideways: false, ruling: nil, at: .zero) }
            ?? r.editor.addFrame(tableBox(0, 0, 400, 500))
        r.editor.selection = [frame]
        r.editor.setRuling(ruling)
        let note = f.note(100, 300)
        r.editor.selection = []
        r.drag(at(200, 200), at(200, 250))
        #expect(f.corner(note) == at(100, 350) && (r.c.roomPage?.id == frame) == isPage)
        #expect(f.corner(frame).y == (isPage ? 0 : 50), "a frame moves whole")
    }

    @Test func aThingInAFrameOnAPageMakesRoomOnThatPage() {
        let page = r.page(at: .zero)
        _ = r.editor.addFrame(tableBox(50, 200, 300, 200))
        let note = f.note(100, 250)
        r.editor.selection = [note]
        r.c.tool = .room
        #expect(r.c.roomPage?.id == page && r.c.roomLine?.place == at(125, 245), "just above it")
    }

    // MARK: Closing

    @Test func closingStopsBeforeThingsTouch() {
        let (above, below, beside) = (f.note(0, 0), f.note(0, 300), f.note(200, 400))
        r.down(-1_000, from: 200)
        #expect(f.corner(above) == at(0, 0) && f.corner(below) == at(0, 60) && f.corner(beside) == at(200, 160))
        #expect(r.c.roomStop == .touching)
        #expect(r.c.roomLine?.place.y == -40, "the line goes with what it moves")
        // Things that are as close as that already stay so.
        r.down(-30, from: 55)
        #expect(f.corner(below) == at(0, 60))
    }

    @Test func closingStopsAtWhatIsLockedAndAtTheTitleOfAFrame() {
        let locked = f.note(0, 200)
        r.lock(locked)
        let note = f.note(0, 400)
        r.down(-1_000, from: 100)
        #expect(f.corner(locked) == at(0, 200) && f.corner(note) == at(0, 260))
        let other = RoomFixture()
        other.f.note(0, 0)
        let frame = other.editor.addFrame(tableBox(0, 300, 200, 100))
        other.down(-1_000, from: 200)
        #expect(other.f.corner(frame) == at(0, 60 + FrameTitle.room))
    }

    /// Boards as people leave them, closed up and opened from anywhere.
    @Test func nothingIsEverPushedOverAnythingElse() {
        for seed in 1...60 {
            var dice = Dice(seed)
            let editor = OutlineBoards.lived(&dice)
            let c = CanvasController(editor: editor)
            c.tool = .room
            let before = editor.board
            let start = at(Double.random(in: 0...1_900, using: &dice), Double.random(in: -50...450, using: &dice))
            let reach = Double.random(in: -900...(-20), using: &dice)
            let isDown = Bool.random(using: &dice)
            c.pointerDown(at: start, time: 0)
            for share in [0.1, 0.5, 1] {
                c.pointerMoved(to: start + (isDown ? at(0, reach * share) : at(reach * share, 0)), time: 0)
            }
            c.pointerUp(at: start, time: 1)
            let (old, new) = (before.items, editor.board.items)
            let solid = old.indices.filter { !old[$0].isConnector }
            for i in solid {
                for j in solid where j > i && old[i].bounds.isClear(of: old[j].bounds) {
                    #expect(new[i].bounds.isClear(of: new[j].bounds), "seed \(seed)")
                }
            }
            for (was, now) in zip(old, new) where was.locked { #expect(was.frame == now.frame, "seed \(seed)") }
            #expect(old.map(\.meta.container) == new.map(\.meta.container), "seed \(seed)")
            if editor.canUndo, editor.board != before { editor.undo() }
            #expect(editor.board == before, "seed \(seed)")
        }
    }
}

private extension Rect {
    /// Whether two boxes do not share any area.
    func isClear(of o: Rect) -> Bool {
        let slack = 1e-6
        return maxX <= o.minX + slack || o.maxX <= minX + slack || maxY <= o.minY + slack || o.maxY <= minY + slack
    }
}
