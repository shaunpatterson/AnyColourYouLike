import Foundation
import Testing

@testable import AnyColourCore

private func box(_ x: Double, _ y: Double, _ width: Double = 100, _ height: Double = 100) -> Item {
    Item(content: .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: width, height: height))))
}

private func editor(_ items: [Item]) -> Editor { Editor(board: Board(title: "t", items: items)) }

private func line(_ e: Editor, _ position: Int) -> Connector? {
    if case .connector(let line) = e.board.items[position].content { line } else { nil }
}

struct ArrangeTests {
    @Test(arguments: [
        (Editor.Alignment.left, at(0, 0), at(0, 200)), (.centerX, at(125, 0), at(150, 200)),
        (.right, at(250, 0), at(300, 200)), (.top, at(0, 0), at(300, 0)), (.centerY, at(0, 80), at(300, 100)),
        (.bottom, at(0, 160), at(300, 200)),
    ])
    func aligningTwoItemsMovesThemOneWayOnly(alignment: Editor.Alignment, first: Point, second: Point) {
        let e = editor([box(0, 0), box(300, 200, 50, 60)])
        e.selectAll()
        e.align(alignment)
        #expect(e.board.items.map { at($0.frame.x, $0.frame.y) } == [first, second])
    }

    /// The outermost two stay and the gaps between come out equal, in the order things lie along that axis.
    @Test func distributingLeavesEqualGapsBetweenItemsOfAnySize() {
        let items = [box(0, 400, 20, 30), box(50, 0, 10, 100), box(200, 110, 60, 50)]
        let e = editor(items)
        e.selectAll()
        e.distribute(.vertical)
        #expect(e.board.items.map(\.frame.y) == [400, 0, 225] && e.board.items.map(\.frame.x) == [0, 50, 200])
        e.undo()
        e.distribute(.horizontal)
        #expect(e.board.items.map(\.frame.x) == [0, 105, 200] && e.board.items.map(\.frame.y) == [400, 0, 110])
    }

    @Test func ungroupedItemsAreSelectedOnTheirOwnAgain() {
        let e = editor([box(0, 0), box(200, 0)])
        e.selectAll()
        e.group()
        e.copy()
        e.paste()
        e.select(e.board.items[3].id)
        #expect(e.selection == Set(e.board.items[2...].map(\.id)), "a copied group is a group of its own")
        e.ungroup()
        e.select(e.board.items[3].id)
        #expect(e.selection == [e.board.items[3].id])
    }

    /// Moving or turning a line with one of the two items it joins lets go of the other.
    @Test(arguments: [0, 1], [true, false])
    func aLineStaysAttachedOnlyToWhatMovesWithIt(mate: Int, turning: Bool) {
        let items = [box(0, 0), box(300, 0)]
        let e = editor(items)
        let ends = items.map { Connector.End(item: $0.id, point: .zero) }
        let id = e.insert(.connector(Connector(start: ends[0], end: ends[1])))
        e.selection = [id, items[mate].id]
        if turning { e.rotate(by: 0.3) } else { e.move(by: at(0, 40)) }
        #expect([line(e, 2)?.start.item, line(e, 2)?.end.item] == (0...1).map { $0 == mate ? items[$0].id : nil })
    }

    @Test func turningPastFullCircleCarriesOnFromTheStart() {
        let e = editor([box(0, 0)])
        e.selectAll()
        for _ in 0..<3 { e.rotate(by: .pi * 0.75) }
        #expect(abs(e.board.items[0].rotation - .pi / 4) < 1e-9)
    }

    @Test(arguments: Editor.Axis.allCases)
    func everyKindIsMirroredAboutTheMiddleOfTheSelection(axis: Editor.Axis) throws {
        let frame = Rect(x: 200, y: 150, width: 60, height: 30)
        let e = editor([
            box(0, 0, 40, 20), Item(content: .picture(Picture(frame: frame, asset: "a")), rotation: 0.5),
            Item(content: .ink([pen([at(20, 30), at(120, 90)])])),
            Item(content: .connector(Connector(start: .init(point: at(10, 20)), end: .init(point: at(90, 70))))),
        ])
        e.selectAll()
        let before = e.board
        let middle = try #require(e.selectionFrame).center
        func mirrored(_ p: Point) -> Point {
            axis == .horizontal ? at(2 * middle.x - p.x, p.y) : at(p.x, 2 * middle.y - p.y)
        }
        e.flip(axis)
        guard case .shape(let shape) = e.board.items[0].content, case .picture(let picture) = e.board.items[1].content,
            case .ink(let ink) = e.board.items[2].content
        else { return }
        let flips = axis == .horizontal ? [true, nil] : [nil, true]
        #expect([shape.flipHorizontal, shape.flipVertical] == flips)
        #expect([picture.flipHorizontal, picture.flipVertical] == flips && e.board.items[1].rotation == -0.5)
        #expect(
            isNear(shape.frame.center, mirrored(at(20, 10))) && isNear(picture.frame.center, mirrored(frame.center)))
        #expect(zip(ink[0].boardPoints, [at(20, 30), at(120, 90)]).allSatisfy { isNear($0, mirrored($1)) })
        #expect(line(e, 3)?.start.point == mirrored(at(10, 20)) && line(e, 3)?.end.point == mirrored(at(90, 70)))
        e.flip(axis)
        guard case .shape(let again) = e.board.items[0].content else { return }
        #expect(again.flipHorizontal == nil && again.flipVertical == nil, "twice is back as it was")
        #expect(zip(e.board.items, before.items).allSatisfy { isNear($0.frame.center, $1.frame.center) })
    }

    /// Whatever part is asked for, some of the picture shows, none from outside it, and nothing is stretched.
    @Test(arguments: [
        (Rect(x: 0.5, y: 0.25, width: 0.25, height: 0.5), Rect(x: 0.5, y: 0.25, width: 0.25, height: 0.5)),
        (Rect(x: 0.75, y: 0.5, width: 9, height: 9), Rect(x: 0.75, y: 0.5, width: 0.25, height: 0.5)),
        (Rect(x: -3, y: -3, width: 0.5, height: 0.5), Rect(x: 0, y: 0, width: 0.5, height: 0.5)),
        (Rect(x: 0.5, y: 0.5, width: 0, height: -1), Rect(x: 0.5, y: 0.5, width: 0.05, height: 0.05)),
    ])
    func aCropStaysInsideThePicture(asked: Rect, given: Rect) {
        let picture = Picture(frame: Rect(x: 0, y: 0, width: 400, height: 200), asset: "a")
        let e = editor([Item(content: .picture(picture))])
        e.crop(e.board.items[0].id, to: Rect(x: 0, y: 0, width: 0.5, height: 0.5))
        e.crop(e.board.items[0].id, to: asked)
        guard case .picture(let cropped) = e.board.items[0].content else { return }
        #expect(cropped.crop == given)
        #expect(abs(cropped.frame.width - 400 * given.width) < 1e-9)
        #expect(abs(cropped.frame.height - 200 * given.height) < 1e-9)
    }

    @Test func aPictureCroppedPastItsFarCornerStillShowsSomething() {
        let picture = Picture(frame: Rect(x: 0, y: 0, width: 400, height: 200), asset: "a")
        let e = editor([Item(content: .picture(picture))])
        e.crop(e.board.items[0].id, to: Rect(x: 2, y: 2, width: 1, height: 1))
        let frame = e.board.items[0].frame
        #expect(abs(frame.width - 20) < 1e-9 && abs(frame.height - 10) < 1e-9)
    }

    @Test func erasingLeavesTheOtherStrokesAndThenNoEmptyItem() {
        let strokes = [0.0, 20, 40].map { pen([at(0, $0), at(100, $0)]) }
        let e = editor([Item(content: .ink(strokes)), box(0, 200)])
        e.selectAll()
        e.erase(at: at(50, 20), radius: 3)
        #expect(e.board.items[0].content == .ink([strokes[0], strokes[2]]) && e.selection.count == 2)
        for y in [0.0, 40] { e.erase(at: at(50, y), radius: 3) }
        #expect(e.board.items.count == 1 && e.selection == [e.board.items[0].id])
    }

    @Test func aRemovedLayerIsGoneAndAHiddenOneTakesTheSelection() {
        let e = editor([box(0, 0)])
        let (shown, hidden) = (e.addLayer(named: "shown"), e.addLayer(named: "hidden"))
        e.setLayer(hidden, hidden: true)
        e.selectAll()
        e.moveSelection(toLayer: hidden)
        #expect(e.selection.isEmpty, "nobody can see what is selected")
        e.removeLayer(shown)
        #expect(e.board.layers.map(\.id) == [hidden])
    }

    @Test func votesAddUpUntilNoneAreLeft() {
        let e = editor([box(0, 0)])
        e.selectAll()
        var counts: [Int?] = []
        for change in [1, 1, -1, -1, -1, 1] {
            e.vote(change)
            counts.append(e.board.items[0].meta.votes)
        }
        #expect(counts == [1, 2, 1, nil, nil, 1])
    }
}

struct UndoTests {
    private func names(_ e: Editor) -> [String] { e.board.items.map(\.text) }

    private func add(_ name: String, to e: Editor) {
        e.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 9, height: 9), text: name)))
    }

    @Test func undoAndRedoGoBackAndForthUntilSomethingNewIsDone() {
        let e = editor([])
        #expect(!e.canUndo && !e.canRedo && !e.canPaste)
        add("a", to: e)
        add("b", to: e)
        for _ in 0..<2 {
            e.undo()
            e.undo()
            #expect(names(e).isEmpty && !e.canUndo && e.canRedo)
            e.redo()
            e.redo()
            #expect(names(e) == ["a", "b"] && e.canUndo && !e.canRedo)
        }
        e.undo()
        add("c", to: e)
        #expect(!e.canRedo)
        e.redo()
        #expect(names(e) == ["a", "c"])
        e.undo()
        #expect(names(e) == ["a"])
    }

    @Test func aVeryLongHistoryLosesItsOldestSteps() {
        let e = editor([])
        for n in 0..<203 { add("\(n)", to: e) }
        while e.canUndo { e.undo() }
        #expect(names(e) == ["0", "1", "2"])
    }

    @Test func undoInTheMiddleOfADragTakesTheDragBack() {
        let e = editor([box(0, 0)])
        e.selectAll()
        e.move(by: at(10, 0))
        e.beginTransaction()
        e.move(by: at(100, 0))
        e.undo()
        #expect(e.board.items[0].frame.x == 10)
        e.endTransaction()
        e.undo()
        #expect(e.board.items[0].frame.x == 0 && !e.canUndo)
    }
}
