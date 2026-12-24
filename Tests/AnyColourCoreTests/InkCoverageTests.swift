import Foundation
import Testing

@testable import AnyColourCore

private func editor(_ contents: [Item.Content]) -> Editor {
    Editor(board: Board(title: "t", items: contents.map { Item(content: $0) }))
}

/// `box` with its sides swapped, or as it is.
private func turned(_ box: Rect, _ upright: Bool) -> Rect {
    upright ? Rect(x: box.y, y: box.x, width: box.height, height: box.width) : box
}

private func turned(_ stroke: Stroke, _ upright: Bool) -> Stroke {
    var result = stroke
    if upright {
        for i in stroke.points.indices {
            (result.points[i].x, result.points[i].y) = (stroke.points[i].y, stroke.points[i].x)
        }
    }
    return result
}

/// How much has to be scribbled over, or surrounded, for something to count as meant.
struct InkCoverageTests {
    /// The item covers (100, 100) to (300, 200). A mark under the scribble shows that it was one.
    @Test(arguments: [
        (Rect(x: 92, y: 110, width: 216, height: 80), true), (Rect(x: 92, y: 98, width: 216, height: 52), true),
        (Rect(x: 92, y: 98, width: 216, height: 30), false), (Rect(x: 92, y: 150, width: 216, height: 52), true),
        (Rect(x: 92, y: 172, width: 216, height: 30), false), (Rect(x: 92, y: 110, width: 160, height: 80), true),
        (Rect(x: 92, y: 110, width: 138, height: 80), false), (Rect(x: 148, y: 110, width: 160, height: 80), true),
        (Rect(x: 170, y: 110, width: 138, height: 80), false), (Rect(x: 92, y: 210, width: 216, height: 80), false),
    ])
    func anItemIsScratchedOutWhenMostOfItIsCovered(scribble: Rect, erased: Bool) {
        for upright in [false, true] {
            let item = turned(Rect(x: 100, y: 100, width: 200, height: 100), upright)
            let middle = turned(scribble, upright).center
            let e = editor([.sticky(Sticky(frame: item)), .ink([drawn([middle, middle + at(8, 8)])])])
            #expect(e.scratchOut(turned(zigzag(scribble), upright), minimumSize: 40))
            #expect(e.board.items.count == (erased ? 0 : 1))
        }
    }

    @Test(arguments: [false, true])
    func aLongLineGoesOnlyIfTheScribbleRunsBackAndForthAcrossIt(upright: Bool) {
        let scribble = turned(zigzag(Rect(x: 100, y: 100, width: 140, height: 40)), upright)
        let across = turned(pen([at(170, -300), at(170, 600)]), upright)
        let along = turned(pen([at(-300, 120), at(600, 120)]), upright)
        let e = editor([.ink([across, along])])
        #expect(e.scratchOut(scribble, minimumSize: 40))
        #expect(e.board.items.map(\.content) == [.ink([along])])
    }

    @Test func aLineWhoseTipIsOutsideTheLoopIsStillSurrounded() {
        for (reach, isIn) in [(95.0, true), (60, false)] {
            let e = editor([.ink([pen([at(0, 0), at(100, 0)])])])
            e.finishLasso([at(-10, -10), at(reach, -10), at(reach, 10), at(-10, 10)])
            #expect(e.selection.isEmpty != isIn)
        }
    }

    /// Recolouring is for the fill made from this drawing, not for one left over from another.
    @Test(arguments: [at(30, 0), at(0, 30)], [at(100, 100), at(140, 100), at(100, 140)])
    func fillingLeavesTheFillOfAnotherDrawingAlone(shift: Point, corner: Point) {
        func loop(_ from: Point, _ size: Point) -> Stroke {
            let to = from + size
            return pen([from, at(to.x, from.y), to, at(from.x, to.y), from])
        }
        let e = editor([.ink([loop(.zero, at(100, 100))])])
        e.selectAll()
        e.fill(.yellow)
        e.delete()
        e.insert(.ink([loop(corner == at(100, 100) ? shift : .zero, corner)]))
        e.fill(.green)
        let fills = e.board.items.compactMap { item in
            if case .shape(let shape) = item.content { shape.fill } else { nil }
        }
        #expect(fills == [.yellow, .green])
    }

    @Test func joinedDrawingsAddUpTheirVotesAndKeepALinkAndTheirLines() {
        let e = editor([
            .ink([pen([at(0, 0), at(50, 0)])]), .ink([pen([at(0, 90), at(50, 90)])]),
            .sticky(Sticky(frame: Rect(x: 200, y: 0, width: 50, height: 50))),
        ])
        let ids = e.board.items.map(\.id)
        e.insert(
            .connector(Connector(start: .init(item: ids[2], point: .zero), end: .init(item: ids[0], point: .zero))))
        e.select(ids[0])
        e.vote(2)
        e.setLink("example.com")
        e.selection = Set(ids[..<2])
        e.vote(1)
        e.joinInk()
        let joined = e.board.items[0]
        #expect(joined.meta.votes == 4 && joined.meta.link == "https://example.com")
        guard case .connector(let line) = e.board.items[2].content else { return }
        #expect(line.start.item == ids[2] && line.end.item == joined.id)
        // Taken apart, only the first piece keeps what people said about it.
        e.breakApart()
        #expect(e.board.items.map(\.meta.votes).filter { $0 != nil } == [4])
        #expect(e.board.items.filter { $0.meta.link != nil }.count == 1)
    }
}
