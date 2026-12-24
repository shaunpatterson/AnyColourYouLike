import Foundation
import Testing

@testable import AnyColourCore

/// Highlights and notes made of words picked on a page, and the way back to them.
struct QuotingTests {
    private let f = PassageFixture()
    private var c: CanvasController { f.controller }

    // MARK: Highlights

    private var marks: [Item] { f.editor.board.items.filter { $0.meta.source != nil } }

    @Test func aHighlightLiesOnItsWordsAndGoesWithThePage() throws {
        f.editor.insert(.ink([pen([at(0, 0), at(9, 9)])]), select: false)
        f.change { $0.rotation = .pi / 2 }
        f.begin()
        // Turned about (200, 200): what was at (x, y) is at (400 - y, x).
        f.drag(at(340, 190), at(340, 310))
        #expect(c.passage?.text == "quick brown")
        c.highlightPassage()
        let mark = try #require(marks.first)
        #expect(marks.count == 1 && mark.kindName == "Shape" && mark.quoted == nil)
        #expect(mark.bounds.center.distance(to: at(340, 250)) < 0.01 && abs(mark.bounds.height - 220) < 0.01)
        #expect(f.editor.board.items.map(\.id)[1] == mark.id, "over the page and under the writing")
        f.editor.select(f.page)
        f.editor.move(by: at(50, 0))
        #expect(f.editor.item(mark.id)?.bounds.center.distance(to: at(390, 250)) ?? 9 < 0.01)
    }

    @Test func highlightingAgainTakesItOffAndEachIsOneStep() {
        let before = f.editor.board
        f.begin()
        f.pick(0, 3)
        c.highlightPassage()
        let highlighted = f.editor.board
        #expect(marks.count == 1 && c.isPassageHighlighted)
        f.tap(f.middle(5), extending: false)
        #expect(!c.isPassageHighlighted, "other words")
        f.tap(f.middle(1), extending: false)
        c.highlightPassage()
        #expect(f.editor.board == before, "a group of one is none")
        f.editor.undo()
        #expect(f.editor.board == highlighted)
        f.editor.undo()
        #expect(f.editor.board == before)
    }

    @Test func aLockedPageIsNotTouched() {
        f.change { $0.locked = true }
        let page = f.editor.item(f.page)
        f.begin()
        f.pick(0, 1)
        c.highlightPassage()
        #expect(f.editor.item(f.page) == page && marks.count == 1 && marks[0].group == nil)
        c.highlightPassage()
        #expect(marks.isEmpty)
        #expect(c.makeNoteFromPassage() != nil && f.editor.item(f.page) == page)
    }

    // MARK: Notes

    @Test func aNoteWithTheWordsLandsBesideThePageAsOneStep() throws {
        let before = f.editor.board
        let id = try f.note()
        let note = try #require(f.editor.item(id))
        #expect(note.text == "quick brown" && note.kindName == "Sticky note")
        #expect(note.frame.minX > 400 && note.frame.minX < 450 && note.frame.minY == 40)
        #expect(note.meta.source?.lines.count == 1 && note.meta.source?.item == f.page)
        f.begin()
        f.pick(0, 0)
        f.tap(f.middle(0), extending: false)
        let second = try #require(c.makeNoteFromPassage().flatMap(f.editor.item))
        #expect(!second.frame.intersects(note.frame) && c.isPickingWords && c.passage == nil, "ready for more")
        f.editor.undo()
        f.editor.undo()
        #expect(f.editor.board == before)
    }

    @Test func aLongPassageFitsWhatItIsPutOn() throws {
        let styles = InsertStyles()
        guard case .sticky(let note) = styles.writing(String(repeating: "words ", count: 45)) else { throw Failure() }
        #expect(note.frame.height > 250)
        guard case .text(let box) = styles.writing(String(repeating: "words ", count: 200)) else { throw Failure() }
        #expect(box.frame.width == 420 && box.frame.height > 400)
    }

    private struct Failure: Error {}

    @Test func aPageInAFrameHasItsNotesThereToo() throws {
        f.editor.addFrame(tableBox(-50, -50, 500, 500))
        f.change { $0.meta.container = f.editor.selection.first }
        let frame = try #require(f.editor.item(f.page)?.meta.container)
        let id = try f.note()
        #expect(f.editor.item(id)?.meta.container == frame)
        #expect(f.editor.item(frame)?.frame.encloses(try #require(f.editor.item(id)).frame) == true)
    }

    // MARK: While reading

    @Test func readingAllowsPickingAndGoingButNoChange() throws {
        let note = try f.note()
        c.isReading = true
        let before = f.editor.board
        #expect(f.begin() && c.tool == .hand)
        f.pick(0, 1)
        #expect(c.passage?.text == "The quick" && c.viewport.origin == .zero)
        c.highlightPassage()
        #expect(c.makeNoteFromPassage() == nil && f.editor.board == before)
        #expect(f.go(note) && c.spotlight?.marks.count == 1 && !c.isPickingWords)
        c.spotlight = nil
        c.viewport = Viewport()
        f.tap(try #require(f.editor.item(note)).frame.center, extending: false)
        #expect(c.activatedItem == note, "a tap on the note asks to go there")
    }

    // MARK: Going back

    /// The middle of the passage as it is shown, on screen.
    private func shown() -> Point? {
        guard let corners = c.spotlight?.marks.first else { return nil }
        return c.viewport.toView(at((corners[0].x + corners[2].x) / 2, (corners[0].y + corners[2].y) / 2))
    }

    @Test func thePassageIsFoundAfterThePageHasChanged() throws {
        let note = try f.note()
        f.change { page in
            page.frame = tableBox(9_000, -4_000, 800, 200)
            page.rotation = .pi
        }
        #expect(f.go(note))
        let corners = try #require(c.spotlight?.marks.first)
        #expect(isNear(corners[0], at(9_520, -3_820)) && isNear(corners[2], at(9_080, -3_840)))
        let place = try #require(shown())
        #expect(tableBox(0, 0, 800, 600).contains(place))

        f.change { $0.rotation = 0 }
        f.editor.crop(f.page, to: Rect(x: 0.5, y: 0, width: 0.5, height: 0.5))
        #expect(f.go(note))
        #expect(isNear(try #require(c.spotlight?.marks.first)[0], at(9_000, -3_980)), "what is left of it")
        f.editor.crop(f.page, to: Rect(x: 0, y: 0.5, width: 1, height: 0.5))
        #expect(f.go(note))
        #expect(isNear(try #require(c.spotlight?.marks.first)[0], at(9_000, -4_000)), "else the page")
    }

    @Test func aPassageTooSmallToReadIsBroughtCloserAndOneInSightStaysPut() throws {
        let note = try f.note()
        c.viewport = Viewport(origin: at(-100, -100), zoom: 1)
        let before = c.viewport
        #expect(f.go(note) && c.viewport == before)
        c.viewport.zoom = 0.1
        #expect(f.go(note) && c.viewport.zoom > 1)
    }

    @Test func aPassageOutOfSightComesToTheMiddle() throws {
        let note = try f.note()
        c.viewport = Viewport(origin: at(5_000, 5_000), zoom: 1)
        #expect(f.go(note))
        #expect(isNear(try #require(shown()), at(400, 300)))
    }

    @Test func whatIsUnderACoverIsNotPointedAt() throws {
        let note = try f.note()
        let cover = f.cover(tableBox(150, 50, 10, 10))
        #expect(f.go(note) && c.spotlight == nil)
        c.toggleCover(cover)
        #expect(f.go(note) && c.spotlight?.marks.count == 1)
    }
}
