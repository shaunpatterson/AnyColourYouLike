import Foundation
import Testing

@testable import AnyColourCore

struct PassageTests {
    private let f = PassageFixture()
    private var c: CanvasController { f.controller }

    // MARK: Picking

    @Test func draggingPicksWholeWordsAcrossLinesAndLeavesTheBoardAlone() {
        let before = f.editor.board
        #expect(f.begin() && c.passage == nil)
        f.pick(1, 3)
        #expect(c.passage?.text == "quick brown fox" && c.passageMarks.count == 2)
        f.pick(4, 0)
        #expect(c.passage?.text == "The quick brown fox jumps", "backwards too")
        f.drag(at(5, 5), at(395, 170))
        #expect(c.passage?.text == "The quick brown fox jumps high", "from the margins")
        #expect(f.editor.board == before && f.editor.selection.isEmpty && !f.editor.canRedo)
    }

    @Test func aTapPicksAWordAndOneBesideThePageEndsIt() {
        f.begin()
        f.tap(f.middle(4), extending: false)
        #expect(c.passage?.text == "jumps")
        f.tap(at(200, 350), extending: false)
        #expect(c.passage == nil && c.isPickingWords, "nothing near")
        f.drag(at(500, 500), at(520, 500))
        #expect(c.isPickingWords && c.viewport.origin.x == -20, "beside the page a drag scrolls")
        f.tap(at(700, 500), extending: false)
        #expect(!c.isPickingWords)
    }

    @Test func eitherEndCanBeMovedAfterwards() {
        f.begin()
        f.pick(1, 2)
        // The end of "brown", then the start of "quick".
        f.drag(at(360, 60), f.middle(5))
        #expect(c.passage?.text == "quick brown fox jumps high")
        f.drag(at(140, 60), f.middle(0))
        #expect(c.passage?.text == "The quick brown fox jumps high")
        f.tap(f.middle(1), extending: true)
        #expect(c.passage?.text == "The quick", "and with Shift")
    }

    @Test func arrowsPickWithoutAPointer() {
        f.begin()
        func press(_ way: CanvasKey.Direction, shift: Bool) {
            c.press(.arrow(way, shift: shift, option: false), in: nil)
        }
        press(.right, shift: false)
        #expect(c.passage?.text == "The")
        press(.right, shift: true)
        press(.right, shift: true)
        press(.left, shift: true)
        #expect(c.passage?.text == "The quick")
        press(.down, shift: false)
        #expect(c.passage?.text == "jumps" && c.passageFocus == tableBox(140, 100, 100, 40))
        press(.up, shift: true)
        #expect(c.passage?.text == "quick brown fox jumps")
        press(.left, shift: false)
        press(.left, shift: false)
        #expect(c.passage?.text == "The" && f.editor.selection.isEmpty, "it stops at the first")
    }

    @Test func thePencilAndAFingerPickAndNeitherDrawsNorScrolls() {
        let settings = TouchSettings(pencilDraws: true, fingerDraws: true, oneFingerScrolls: true, tapsUndo: true)
        #expect(c.routing(settings).role(pencil: true, onHandle: false) == .ink)
        f.begin()
        #expect(c.routing(settings).role(pencil: true, onHandle: false) == .tool)
        for (time, kind) in [(1.0, TouchGuard.Kind.finger), (5, .pencil)] {
            func touch(_ phase: TouchGuard.Phase, _ place: Point, _ later: Double) {
                _ = c.touch(
                    [
                        TouchGuard.Touch(
                            id: Int(time), kind: kind, phase: phase, place: place, time: time + later, radius: 5,
                            taps: 1)
                    ], settings: settings, date: 0)
            }
            c.passages?.pick = nil
            touch(.down, f.middle(0), 0)
            for step in 1...5 { touch(.moved, at(70 + 48 * Double(step), 60), Double(step) / 10) }
            touch(.up, f.middle(2), 0.7)
            #expect(c.passage?.text == "The quick brown", "\(kind)")
        }
        #expect(c.viewport.origin == .zero && f.editor.board.items.count == 1)
    }

    @Test func pickingEndsWithAnotherToolOrSelectionOrWithoutThePage() {
        f.begin()
        c.tool = .pen
        #expect(!c.isPickingWords)
        f.begin()
        f.editor.selection = [f.page]
        #expect(!c.isPickingWords)
        f.tap(at(700, 500), extending: false)
        f.editor.selection = []
        #expect(!c.isPickingWords, "it does not come back")
        f.begin()
        f.editor.change { $0.items.removeAll() }
        #expect(!c.isPickingWords && !f.begin())
    }

    @Test func wordsAreJoinedAsTheyAreRead() {
        func passage(_ words: [(String, Bool)]) -> String? {
            let text = PageText(
                words.enumerated().map { i, word in
                    .init(word.0, box: tableBox(0, Double(i) / 10, 0.1, 0.05), isJoined: word.1)
                })
            return text.passage(0...words.count - 1) { _ in true }?.text
        }
        #expect(passage([("exam-", false), ("ple", false), ("of", false)]) == "exam-ple of")
        #expect(passage([("a", false), ("-", false), ("b", false)]) == "a - b")
        #expect(passage([("東京", false), ("は", true)]) == "東京は")
        #expect(PageText([]).passage(0...3) { _ in true } == nil)
    }

    // MARK: What cannot be seen

    @Test func wordsUnderAClosedCoverCannotBePicked() {
        // Over a corner of "quick" only.
        let cover = f.cover(tableBox(230, 70, 5, 5))
        f.begin()
        f.pick(0, 2)
        #expect(c.passage?.text == "The … brown" && c.passageMarks.count == 2)
        f.tap(at(180, 60), extending: false)
        #expect(c.passage?.text != "quick")
        f.pick(0, 2)
        c.toggleCover(cover)
        #expect(c.passage?.text == "The quick brown", "an open cover hides nothing")
        c.closeAllCovers()
        #expect(c.passage?.text == "The … brown", "nor does what was picked before stay in hand")
        c.highlightPassage()
        #expect(f.editor.board.items.first { $0.meta.source != nil }?.meta.source?.lines.count == 2)
    }

    @Test func aPageUnderACoverIsLeftAlone() throws {
        let page = try #require(f.editor.item(f.page))
        #expect(c.canPickWords(on: page))
        let cover = f.cover(tableBox(-5, -5, 410, 410))
        #expect(!c.canPickWords(on: page) && !f.begin())
        c.toggleCover(cover)
        #expect(c.canPickWords(on: page) && f.begin())
        // A tap on a cover works as ever.
        f.tap(f.middle(0), extending: false)
        #expect(c.openCovers.isEmpty && c.passage == nil)
    }

    @Test func wordsCroppedAwayCannotBePicked() {
        f.editor.crop(f.page, to: Rect(x: 0, y: 0, width: 1, height: 0.22))
        f.begin()
        f.drag(f.middle(0), at(395, 85))
        #expect(c.passage?.text == "The quick brown")
    }
}
