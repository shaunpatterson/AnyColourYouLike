import Foundation
import Testing

@testable import AnyColourCore

/// What somebody does on the board to parts of a diagram, and what becomes of it when the diagram changes.
struct SequenceByHandTests {
    private let d: SequenceOnDesk
    private var editor: Editor { d.editor }
    private var frame: UUID { d.frame }

    init() throws { d = try SequenceOnDesk() }

    // MARK: Moved

    @Test func aMovedBoxTakesItsLineAlongAndCountsOnce() throws {
        let start = try d.part("@A.life").frame
        d.move(try d.part("@A.box").id, 0, -30)
        #expect(try d.part("@A.life").frame.y < start.y - 20)
        #expect(try d.known().byHand == .init(moved: 1) && !d.known().byHand.isEmpty)
    }

    @Test func aMovedArrowStaysAsFarFromItsPlace() throws {
        let (two, note) = (try d.part("1.line").frame, try d.part("2.note").frame)
        d.move(try d.part("1.line").id, 0, 7)
        #expect(try d.known().byHand.moved == 1)
        try d.insertStep(at: 1, "new")
        let shift = try d.part("3.note").frame.y - note.y
        #expect(try shift > 10 && abs(d.part("2.line").frame.y - two.y - shift - 7) < 0.01)
        #expect(try d.part("2.line").frame.width == two.width)
    }

    @Test(arguments: [true, false])
    func oneEndOfAnArrowIsEnoughToHaveMovedIt(isStart: Bool) throws {
        editor.selection = [try d.part("1.line").id]
        editor.setLineStyle { line in
            if isStart { line.start.point.y += 9 } else { line.end.point.y += 9 }
        }
        #expect(try d.known().byHand.moved == 1)
    }

    @Test func aResizedNoteKeepsItsSize() throws {
        let (note, four) = (try d.part("2.note"), try d.part("4.line").frame)
        d.edit(note.id) { $0 = Rect(x: $0.x - 9, y: $0.y + 3, width: $0.width + 40, height: $0.height + 20) }
        try d.insertStep(at: 0, "new")
        let (now, shift) = (try d.part("3.note").frame, try d.part("5.line").frame.y - four.y)
        #expect(now.width == note.frame.width + 40 && now.height == note.frame.height + 20)
        #expect(abs(now.x - note.frame.x + 9) < 0.01 && abs(now.y - note.frame.y - 3 - shift) < 0.01)
    }

    @Test func aDiagramSetOutByAnotherVersionWasNotMovedByHand() throws {
        editor.change { board in
            for i in board.items.indices where board.items[i].meta.part?.key == "2.note" {
                guard let old = board.items[i].meta.part else { continue }
                board.items[i].frame = board.items[i].frame.offsetBy(Point(x: 5, y: 9))
                board.items[i].meta.part = SequencePart(
                    key: old.key, place: old.place.offsetBy(Point(x: 5, y: 9)), about: old.about)
            }
        }
        #expect(try d.known().byHand.isEmpty)
    }

    // MARK: The frame

    @Test func aFrameMadeLargerStaysSoUntilItIsPutBack() throws {
        let (old, note) = (try #require(editor.item(frame)).frame, try d.part("2.note").frame)
        d.edit(frame) { $0 = $0.insetBy(-60) }
        #expect(try d.known().byHand.moved == 0 && d.part("2.note").frame == note)
        try d.change { $0.title = "New" }
        #expect(editor.item(frame)?.frame == old.insetBy(-60) && editor.item(frame)?.text == "New")
        #expect(try d.part("2.note").frame == note)
        editor.selection = [frame]
        editor.setColor(.red)
        let colored = editor.item(frame)?.content
        try d.change { _ in }
        #expect(editor.item(frame)?.content == colored)
        try d.change(tidied: true) { _ in }
        #expect(editor.item(frame)?.frame == old && editor.item(frame)?.content != colored)
    }

    @Test func theFrameGrowsAndShrinksWithTheStepsAndHoldsWhatWasMoved() throws {
        let old = try #require(editor.item(frame)).frame
        try d.insertStep(at: 0, "new")
        #expect(try #require(editor.item(frame)).frame.height > old.height + 10)
        try d.change { $0.steps.removeFirst() }
        #expect(editor.item(frame)?.frame == old)
        // Any further, and it would leave the frame.
        d.move(try d.part("2.note").id, old.maxX - 5 - (try d.part("2.note").frame.midX), 0)
        try d.change { $0.title = "Wide" }
        #expect(try #require(editor.item(frame)).frame.insetBy(5).encloses(d.part("2.note").frame))
    }

    @Test func newPartsAreInTheFrameAndInTheRightOrder() throws {
        try d.insertStep(at: 4, "new")
        try d.change { diagram in
            diagram.addParticipants("D")
            diagram.steps.append(.init(.note(.init(.over, of: ["D"], words: "last"))))
        }
        #expect(editor.board.items.dropFirst().allSatisfy { $0.meta.container == frame })
        let made = SequenceMaker.pieces(try d.known().diagram, .spectrum).map(\.key)
        #expect(editor.board.items.compactMap { $0.meta.part?.key } == made, "back to front")
        #expect(try d.part("@D.life").meta.part != nil)
        let start = try d.part("@D.life").frame.y
        d.move(try d.part("@D.box").id, 0, 20)
        #expect(try d.part("@D.life").frame.y > start + 10)
    }

    @Test func aStepThatIsMovedAndRewrittenIsStillTheSame() throws {
        let two = try d.part("1.line").id
        editor.selection = []
        try d.change { diagram in
            diagram.steps.swapAt(0, 1)
            diagram.steps[0].kind = .message(.init(from: "B", to: "A", words: "zwei"))
        }
        #expect(try d.part("0.line").id == two && d.part("0.line").text == "zwei" && editor.selection == [frame])
    }

    // MARK: Things beside it

    @Test func whatIsPutBesideAPartGoesWhereThatGoes() throws {
        let keys = ["@A.box", "@B.box", "@C.box", "2.note", "0.line", "4.line", "6.line"]
        let old = try keys.map { try d.part($0).frame }
        let stickers = zip(keys, old).map { key, box in
            let spot =
                key.hasSuffix("line")
                ? Rect(x: box.midX - 3, y: box.minY - 9, width: 6, height: 6)
                : Rect(x: box.maxX + 1, y: box.midY - 3, width: 6, height: 6)
            return editor.insert(.sticky(Sticky(frame: spot)))
        }
        let places = stickers.compactMap { editor.item($0)?.frame }
        try d.insertStep(at: 1, "This is so long that B and C have to make some room for it")
        #expect(try d.part("@C.box").frame.x > old[2].x + 20 && d.part("3.note").frame.y > old[3].y + 20)
        for (i, key) in ["@A.box", "@B.box", "@C.box", "3.note", "0.line", "5.line", "7.line"].enumerated() {
            let (now, sticker) = (try d.part(key).frame, try #require(editor.item(stickers[i])).frame)
            #expect(abs(sticker.x - places[i].x - now.x + old[i].x) < 0.01, "\(key)")
            #expect(abs(sticker.y - places[i].y - now.y + old[i].y) < 0.01, "\(key)")
        }
    }

    @Test func otherThingsOnTheBoardAreNotInThePreview() throws {
        let count = editor.board.items.count
        editor.selection = []
        editor.insert(.sticky(Sticky(frame: Rect(x: -900, y: -900, width: 50, height: 50))))
        let known = try d.known()
        #expect(known.items(of: known.diagram, known.theme, tidied: false).count == count)
    }
}
