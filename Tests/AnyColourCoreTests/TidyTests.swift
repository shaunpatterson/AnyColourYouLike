import Foundation
import Testing

@testable import AnyColourCore

@Suite struct TidyTests {
    private let f = FrameFixture()

    init() {
        f.editor.selection = [f.frame]
        f.editor.delete()
    }

    private func tidy(_ ids: [UUID]) -> [Point] {
        f.editor.selection = Set(ids)
        f.editor.tidyUp()
        let places = ids.map(f.corner)
        let settled = f.editor.board
        f.editor.tidyUp()
        #expect(f.editor.board == settled, "tidying again changes nothing")
        return places
    }

    @Test func aRoughGridKeepsItsRowsAndReadingOrder() {
        let ids = [(5, 0), (120, 14), (238, -9), (-3, 110), (111, 95), (250, 104)].map {
            f.note(Double($0.0), Double($0.1))
        }
        // Whatever order they were made in.
        f.editor.selection = [ids[0]]
        f.editor.bringToFront()
        let before = f.editor.board
        let places = tidy(ids)
        #expect(
            places == [(-3, -9), (67, -9), (137, -9), (-3, 61), (67, 61), (137, 61)].map { Point(x: $0.0, y: $0.1) })
        f.editor.undo()
        #expect(f.editor.board == before, "one step")
    }

    @Test func aRowStaysARowAndAColumnAColumn() {
        let row = [f.note(300, 10), f.note(0, 0), f.note(90, 20)]
        #expect(tidy(row).map(\.x) == [140, 0, 70] && Set(row.map { f.corner($0).y }) == [0])
        let column = [f.note(1_000, 200), f.note(1_010, 0), f.note(990, 90)]
        #expect(tidy(column).map(\.y) == [140, 0, 70] && Set(column.map { f.corner($0).x }) == [990])
    }

    @Test func aSlopeOrAPileBecomesAGrid() {
        let slope = (0..<4).map { f.note(Double($0) * 100, Double($0) * 100) }
        #expect(tidy(slope) == [(0, 0), (70, 0), (0, 70), (70, 70)].map { Point(x: $0.0, y: $0.1) })
        let pile = (0..<4).map { f.note(1_000 + Double($0), 0) }
        #expect(tidy(pile) == [(1_000, 0), (1_070, 0), (1_000, 70), (1_070, 70)].map { Point(x: $0.0, y: $0.1) })
    }

    @Test func mixedSizesLineUpWithoutTouching() {
        let sizes = [(0.0, 0.0, 30.0), (100, 5, 120), (260, 0, 60), (0, 200, 90), (120, 190, 20), (250, 200, 70)]
        let ids = sizes.map { f.note($0.0, $0.1, side: $0.2, color: .yellow) }
        let places = tidy(ids)
        #expect(places.map(\.x) == [0, 110, 250, 0, 110, 250])
        #expect(places.map(\.y) == [0, 0, 0, 140, 140, 140])
        let boxes = ids.map { f.box($0).insetBy(-9) }
        for i in boxes.indices { for j in boxes[(i + 1)...].indices { #expect(!boxes[i].intersects(boxes[j])) } }
    }

    @Test func groupsKeepTogetherAndLinesFollow() {
        let a = f.note(0, 0)
        let b = f.note(130, 30)
        let pair = [f.note(300, 0), f.note(330, 40)]
        f.editor.selection = Set(pair)
        f.editor.group()
        let line = f.editor.insert(
            .connector(Connector(start: .init(item: a, point: .zero), end: .init(item: b, point: .zero))))
        let loose = f.editor.insert(
            .connector(Connector(start: .init(point: Point(x: 0, y: 500)), end: .init(point: Point(x: 9, y: 509)))))
        let looseBefore = f.box(loose)
        f.editor.selection = Set([a, b, line, loose] + pair)
        f.editor.tidyUp()
        #expect(f.corner(a) == .zero && f.corner(b) == Point(x: 70, y: 0))
        #expect(pair.map(f.corner) == [Point(x: 140, y: 0), Point(x: 170, y: 40)])
        #expect(f.box(line) == tableBox(50, 25, 20, 0), "still joined to both")
        #expect(f.box(loose) == looseBefore)
        f.editor.selection = [a, line, loose]
        #expect(!f.editor.canTidy)
    }

    @Test func lockedItemsStayAndNothingIsPutOnThem() {
        let ids = [f.note(0, 0), f.note(200, 0), f.note(0, 100), f.note(200, 100)]
        let locked = f.note(80, 60)
        let pair = [f.note(600, 0), f.note(700, 0)]
        f.editor.selection = Set(pair)
        f.editor.group()
        f.editor.selection = [locked]
        f.editor.setLocked(true)
        f.editor.change { board in
            for i in board.items.indices where board.items[i].id == pair[0] { board.items[i].locked = true }
        }
        f.editor.selection = Set(ids + pair + [locked])
        f.editor.tidyUp()
        #expect(f.corner(locked) == Point(x: 80, y: 60))
        #expect(pair.map(f.corner) == [Point(x: 600, y: 0), Point(x: 700, y: 0)], "one of the group is locked")
        #expect(ids.map(f.corner) == [(0, 130), (70, 130), (0, 200), (70, 200)].map { Point(x: $0.0, y: $0.1) })
    }

    @Test func aFramesContentsAreTidiedAndTheFrameGrowsToFit() {
        let frame = f.editor.addFrame(tableBox(0, 0, 300, 120))
        let ids = [(10, 10), (90, 3), (180, 20), (240, 12), (15, 64)].map { f.note(Double($0.0), Double($0.1)) }
        let before = f.editor.board
        f.editor.selection = [frame]
        f.editor.tidyUp()
        #expect(
            ids.map(f.corner) == [(20, 20), (90, 20), (160, 20), (230, 20), (20, 90)].map { Point(x: $0.0, y: $0.1) })
        #expect(f.box(frame) == tableBox(0, 0, 300, 160))
        #expect(ids.allSatisfy { f.home($0) == frame })
        f.editor.undo()
        #expect(f.editor.board == before)
        f.editor.selection = [frame]
        f.editor.setLocked(true)
        #expect(!f.editor.canTidy)
    }

    @Test func framesAreTidiedWholeWithRoomForTheirTitles() {
        let upper = f.editor.addFrame(tableBox(0, 0, 200, 100))
        let lower = f.editor.addFrame(tableBox(10, 300, 200, 100))
        let note = f.note(50, 330)
        f.editor.selectAll()
        f.editor.tidyUp()
        #expect(f.corner(upper) == .zero && f.corner(lower) == Point(x: 0, y: 100 + 20 + FrameTitle.room))
        #expect(f.corner(note) - f.corner(lower) == Point(x: 40, y: 30))
    }

    @Test func notesStackInAColumnForEachColor() {
        let almostRed = RGBA(r: RGBA.red.r + 1e-5, g: RGBA.red.g, b: RGBA.red.b)
        let a = f.note(0, 0, side: 50, color: .red)
        let b = f.note(100, 3, side: 80, color: .green)
        let c = f.note(300, 0, side: 50, color: .red)
        let d = f.note(0, 200, side: 50, color: .green)
        let e = f.note(100, 200, side: 50, color: almostRed)
        let shape = f.editor.insert(.shape(Shape(kind: .star, frame: tableBox(75, 95, 40, 40))))
        f.editor.selection = [a, b, c, d, e, shape]
        f.editor.stackByColor()
        #expect([a, c, e].map(f.corner) == [(0, 0), (0, 70), (0, 140)].map { Point(x: $0.0, y: $0.1) })
        #expect([b, d].map(f.corner) == [Point(x: 70, y: 0), Point(x: 70, y: 155)], "stepping over the shape")
        #expect(f.corner(shape) == Point(x: 75, y: 95))
        let settled = f.editor.board
        f.editor.stackByColor()
        #expect(f.editor.board == settled)
        f.editor.selection = [a, shape]
        #expect(!f.editor.canStackByColor)
    }
}
