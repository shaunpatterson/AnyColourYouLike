import AnyColourCore
import Foundation
import Testing

private let word = Rect(x: 100, y: 100, width: 120, height: 30)

/// Three upright letter strokes filling `word`.
private func letters() -> [Stroke] {
    [105.0, 160, 215].map { x in drawn([at(x, 100), at(x, 130)], wobble: 0.3) }
}

private func canvas(_ contents: [Item.Content]) -> CanvasController {
    CanvasController(editor: Editor(board: Board(title: "t", items: contents.map { Item(content: $0) })))
}

private func strokes(_ item: Item?) -> [Stroke] {
    if case .ink(let strokes) = item?.content { strokes } else { [] }
}

struct ScratchOutTests {
    private let scrub = zigzag(Rect(x: 92, y: 105, width: 136, height: 20))

    @Test func aZigzagErasesTheInkUnderItAsOneUndoStep() {
        let c = canvas([.ink(letters()), .ink([drawn([at(400, 400), at(500, 400)])])])
        c.commit(scrub, heldStill: false)
        #expect(c.editor.board.items.count == 1 && c.editor.board.items[0].frame.minX > 390)
        c.editor.undo()
        #expect(c.editor.board.items.count == 2 && strokes(c.editor.board.items[0]).count == 3)
        #expect(!c.editor.canUndo)
    }

    @Test func onlyTheScratchedStrokesOfADrawingGo() {
        let far = drawn([at(100, 300), at(220, 300)])
        let c = canvas([.ink(letters() + [far])])
        c.commit(scrub, heldStill: false)
        #expect(strokes(c.editor.board.items.first) == [far])
    }

    @Test func drawingWithThePenAndScratchingItOutWorks() {
        let c = canvas([.ink(letters())])
        c.tool = .pen
        let points = scrub.points.map { at($0.x, $0.y) }
        c.pointerDown(at: points[0], time: 10)
        for (i, p) in points.enumerated().dropFirst() { c.pointerMoved(to: p, time: 10 + Double(i) * 0.005) }
        c.pointerUp(at: points[points.count - 1], time: 11)
        #expect(c.editor.board.items.isEmpty)
        c.editor.undo()
        #expect(strokes(c.editor.board.items.first).count == 3)
    }

    @Test func itemsAndLinesUnderTheScratchAreErased() {
        let line = Connector(start: .init(point: at(160, 96)), end: .init(point: at(160, 134)))
        let c = canvas([
            .sticky(Sticky(frame: word)), .shape(Shape(kind: .rectangle, frame: word)), .connector(line),
        ])
        c.editor.selectAll()
        c.commit(scrub, heldStill: false)
        #expect(c.editor.board.items.isEmpty && c.editor.selection.isEmpty)
        c.editor.undo()
        #expect(c.editor.board.items.count == 3)
    }

    @Test func aDenseUpAndDownScribbleAlsoErases() {
        let c = canvas([.ink([drawn([at(100, 115), at(220, 115)])])])
        let vertices = (0...16).map { i in at(96 + Double(i) * 8, i.isMultiple(of: 2) ? 85 : 145) }
        c.commit(drawn(vertices), heldStill: false)
        #expect(c.editor.board.items.isEmpty)
    }

    /// The ink already there, then what was drawn over it.
    private func survives(_ stroke: Stroke, over contents: [Item.Content] = [.ink(letters())]) -> Bool {
        let c = canvas(contents)
        let before = c.editor.board.items.flatMap { strokes($0) }.count
        c.commit(stroke, heldStill: false)
        let after = c.editor.board.items.flatMap { strokes($0) }
        return after.count == before + 1 && after.contains(stroke)
            && c.editor.board.items.count >= contents.count
    }

    @Test(arguments: ["m", "w", "z", "loops"])
    func writingOverInkDoesNotErase(name: String) {
        let glyph = HandwritingIsNotAShapeTests.letters[name] ?? []
        // Written large, right across the word.
        #expect(survives(drawn(glyph.map { at(100 + $0.x * 2, 85 + $0.y) }, wobble: 0.5)))
    }

    @Test func joinedLettersDoNotErase() {
        let humps = (0...6).flatMap { i in
            let x = 100 + Double(i) * 20
            return [at(x, 135), at(x, 100), at(x + 8, 96), at(x + 16, 102), at(x + 17, 135)]
        }
        #expect(survives(drawn(humps, wobble: 0.5)))
    }

    @Test func shadingASmallAreaDoesNotErase() {
        let box = [at(100, 100), at(130, 100), at(130, 130), at(100, 130), at(100, 100)]
        #expect(survives(zigzag(Rect(x: 104, y: 104, width: 24, height: 22)), over: [.ink([drawn(box)])]))
    }

    @Test func shadingInsideSomethingBigDoesNotEraseIt() {
        let patch = zigzag(Rect(x: 150, y: 150, width: 80, height: 40))
        let big = Rect(x: 0, y: 0, width: 500, height: 400)
        #expect(survives(patch, over: [.shape(Shape(kind: .rectangle, frame: big))]))
        let outline = [at(0, 0), at(500, 0), at(500, 400), at(0, 400), at(0, 0)]
        #expect(survives(patch, over: [.ink([drawn(outline)])]))
    }

    @Test func aZigzagOverNothingSlowlyOrWithTheMarkerIsJustInk() {
        #expect(survives(zigzag(Rect(x: 600, y: 600, width: 120, height: 20))))
        #expect(survives(zigzag(Rect(x: 92, y: 105, width: 136, height: 20), seconds: 6)))
        #expect(survives(zigzag(Rect(x: 92, y: 105, width: 136, height: 20), ink: "com.apple.ink.marker")))
    }

    @Test func theToggleAndLocksProtectContent() {
        let off = canvas([.ink(letters())])
        off.scratchesToErase = false
        off.commit(scrub, heldStill: false)
        #expect(off.editor.board.items.flatMap { strokes($0) }.count == 4)
        let locked = canvas([.sticky(Sticky(frame: word))])
        locked.editor.selectAll()
        locked.editor.setLocked(true)
        locked.commit(scrub, heldStill: false)
        #expect(locked.editor.board.items.count == 2)
    }

    @Test func sizeIsJudgedOnScreenNotOnTheBoard() {
        let c = canvas([.ink([drawn([at(10, 10), at(30, 10)], wobble: 0.1)])])
        c.viewport.zoom = 4
        c.commit(zigzag(Rect(x: 5, y: 5, width: 30, height: 10)), heldStill: false)
        #expect(c.editor.board.items.isEmpty)
    }
}

struct BreakApartAndJoinTests {
    @Test func aDrawingSplitsIntoItsStrokesInOneStep() {
        let c = canvas([.ink(letters())])
        let original = c.editor.board.items[0].id
        #expect(!c.editor.canBreakApart)
        c.editor.selectAll()
        #expect(c.editor.canBreakApart)
        c.editor.breakApart()
        #expect(c.editor.board.items.map { strokes($0).count } == [1, 1, 1])
        #expect(c.editor.board.items[0].id == original && c.editor.selection.count == 3)
        #expect(!c.editor.canBreakApart)
        c.editor.undo()
        #expect(c.editor.board.items.count == 1)
    }

    @Test func aCombinedShapeSplitsWhereItsOutlinesAre() throws {
        // A square on the left and a round blob on the right, sharing one frame.
        let path: [PathElement] = [
            .move(x: 0, y: 0), .line(x: 0.25, y: 0), .line(x: 0.25, y: 1), .line(x: 0, y: 1), .close,
            .move(x: 0.5, y: 0.5), .cubic(c1x: 0.5, c1y: 0, c2x: 1, c2y: 0, x: 1, y: 0.5),
            .quad(cx: 0.75, cy: 1.5, x: 0.5, y: 0.5), .close, .move(x: 0.9, y: 0.9),
        ]
        var shape = Shape(kind: .custom, frame: Rect(x: 100, y: 200, width: 400, height: 100), path: path)
        shape.text = "both"
        let c = canvas([.shape(shape)])
        c.editor.selectAll()
        c.editor.breakApart()
        let parts = c.editor.board.items.compactMap { item in
            if case .shape(let shape) = item.content { shape } else { nil }
        }
        try #require(parts.count == 2)
        #expect(parts[0].frame == Rect(x: 100, y: 200, width: 100, height: 100))
        // The curves' control points reach further than the outline; the frame follows the outline.
        #expect(abs(parts[1].frame.x - 300) < 0.5 && abs(parts[1].frame.width - 200) < 0.5)
        #expect(abs(parts[1].frame.y - 212.5) < 0.5 && abs(parts[1].frame.maxY - 300) < 0.5)
        #expect(parts.map(\.text) == ["both", ""])
        #expect(parts[0].path?.first == .move(x: 0, y: 0) && parts[0].path?.last == .close)
    }

    @Test func flippedAndTurnedShapesBreakWhereTheyWereShown() throws {
        let path: [PathElement] = [
            .move(x: 0, y: 0), .line(x: 0.2, y: 0), .line(x: 0.2, y: 1), .close, .line(x: 0, y: 1), .line(x: 0.1, y: 1),
            .move(x: 0.8, y: 0.5), .line(x: 1, y: 0.5),
        ]
        var shape = Shape(kind: .custom, frame: Rect(x: 0, y: 0, width: 100, height: 100), path: path)
        shape.flipHorizontal = true
        let e = Editor(board: Board(title: "t", items: [Item(content: .shape(shape), rotation: .pi / 2)]))
        e.selectAll()
        e.breakApart()
        try #require(e.board.items.count == 3)
        // Flipped, the first outline is on the right; turned a quarter, that is at the bottom.
        let first = e.board.items[0].frame.center
        #expect(abs(first.x - 50) < 1 && abs(first.y - 90) < 1)
        // The straight line was on the left once flipped, so it turns to the top, and keeps a visible frame.
        let flat = e.board.items[2].frame
        #expect(abs(flat.midY - 10) < 1 && flat.height >= 1)
    }

    @Test func singlePiecesAndLockedItemsAreLeftAlone() {
        let c = canvas([
            .ink([letters()[0]]),
            .shape(Shape(kind: .custom, frame: word, path: [.move(x: 0, y: 0), .line(x: 1, y: 1)])),
            .shape(Shape(kind: .rectangle, frame: word)), .sticky(Sticky(frame: word)),
        ])
        c.editor.selectAll()
        #expect(!c.editor.canBreakApart && !c.editor.canJoin)
        c.editor.breakApart()
        c.editor.joinInk()
        #expect(c.editor.board.items.count == 4 && !c.editor.canUndo)
        let locked = canvas([.ink(letters())])
        locked.editor.selectAll()
        locked.editor.setLocked(true)
        #expect(!locked.editor.canBreakApart)
    }

    @Test func selectedDrawingsJoinIntoOneThatKeepsNotesAndLines() throws {
        let marks = letters()
        let c = canvas([.ink([marks[0]]), .sticky(Sticky(frame: word)), .ink([marks[1]]), .ink([marks[2]])])
        let ids = c.editor.board.items.map(\.id)
        c.editor.setComment("one", of: ids[0])
        c.editor.setComment("two", of: ids[2])
        c.editor.insert(.connector(Connector(start: .init(item: ids[0], point: .zero), end: .init(point: at(0, 0)))))
        c.editor.insert(
            .connector(Connector(start: .init(item: ids[0], point: .zero), end: .init(item: ids[2], point: .zero))))
        c.editor.selection = Set(ids)
        #expect(c.editor.canJoin)
        c.editor.joinInk()
        let items = c.editor.board.items
        try #require(items.count == 4)
        #expect(strokes(items[1]) == marks && items[1].meta.comment == "one\ntwo")
        #expect(c.editor.selection == [ids[1], items[1].id])
        guard case .connector(let loose) = items[2].content, case .connector(let both) = items[3].content else {
            Issue.record("lines were lost")
            return
        }
        #expect(loose.start.item == items[1].id)
        #expect(both.start.item == items[1].id && both.end.item == nil)
        c.editor.undo()
        #expect(c.editor.board.items.count == 6)
    }
}
