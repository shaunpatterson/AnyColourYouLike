import Foundation
import Testing

@testable import AnyColourCore

/// Make Room among things that are nearly in the way, and the line itself.
struct RoomEdgeTests {
    private let r = RoomFixture()
    private var f: FrameFixture { r.f }

    // MARK: Closing

    @Test(arguments: [(50.0, 100.0), (-50, 100), (100, 50), (100, -50)])
    func thingsPassEachOtherWhenTheyOnlyShareAnEdge(x: Double, y: Double) {
        let (stays, moves) = (f.note(0, 0), f.note(x, y))
        if y == 100 {
            r.down(-60, from: 75)
            #expect(f.corner(moves) == at(x, 40))
        } else {
            r.drag(at(75, -500), at(15, -500))
            #expect(f.corner(moves) == at(40, y))
        }
        #expect(f.corner(stays) == .zero && r.c.roomStop == nil)
    }

    @Test func ofSeveralTheNearestTwoDecide() {
        let above = [f.note(0, 0), f.note(200, 40)]
        let below = [f.note(0, 300), f.note(200, 320), f.note(0, 400)]
        r.down(-1_000, from: 200)
        #expect(above.map(f.corner) == [at(0, 0), at(200, 40)])
        #expect(below.map { f.corner($0).y } == [80, 100, 180], "the second pair is the closer one")
    }

    @Test func whatOverlapsAlreadyIsNotPushedFurther() {
        let (_, half) = (f.note(0, 0), f.note(0, 30))
        r.down(-40, from: 40)
        #expect(f.corner(half) == at(0, 30) && r.c.roomStop == .touching)
    }

    @Test func aLockedBackgroundAndWhatLiesInTheMiddleAreNotInTheWay() {
        let background = f.note(-100, -100, side: 600, color: .yellow)
        r.lock(background)
        let note = f.note(0, 300)
        r.down(-150, from: 250)
        #expect(f.corner(note) == at(0, 150) && f.corner(background) == at(-100, -100))
        let other = RoomFixture()
        let large = other.f.note(0, 100, side: 300, color: .yellow)
        let dot = other.f.note(140, 230, side: 20, color: .red)
        other.lock(dot)
        other.down(-60, from: 50)
        #expect(other.f.corner(large) == at(0, 40) && other.f.corner(dot) == at(140, 230))
    }

    @Test func linesAreNotInTheWay() {
        let note = f.note(0, 200)
        r.editor.insert(.connector(Connector(start: .init(point: at(-50, 100)), end: .init(point: at(90, 100)))))
        r.down(-150, from: 150)
        #expect(f.corner(note) == at(0, 50))
    }

    // MARK: What goes together

    @Test func aLooseStartBeyondTheLineMoves() throws {
        let above = f.note(0, 0)
        f.note(0, 200)
        let line = r.editor.insert(
            .connector(Connector(start: .init(point: at(300, 250)), end: .init(item: above, point: .zero))))
        r.down(100, from: 100)
        #expect(try r.line(line).start.point == at(300, 350) && r.line(line).end.item == above)
    }

    @Test func aLineInAGroupSaysNothingAboutItsBox() {
        let long = r.editor.insert(
            .connector(Connector(start: .init(point: at(25, -400)), end: .init(point: at(25, 900)))))
        let note = f.note(0, 200)
        let after = r.editor.insert(
            .connector(Connector(start: .init(point: at(35, -400)), end: .init(point: at(35, 900)))))
        r.group(long, note, after)
        r.c.tool = .room
        r.c.pointerDown(at: at(-300, 150), time: 0)
        #expect(r.c.roomPlan?.boxes == [tableBox(0, 200, 50, 50)] && r.c.roomPlan?.nearest == note)
    }

    @Test func aPlainArrowBetweenNodesKeepsThemTogetherToo() {
        let nodes = [0.0, 400].map { MapTheme.earth.makeNode("N", .item, at: at(0, $0), id: UUID()) }
        r.editor.change { $0.items += nodes }
        r.editor.arrow(nodes[0].id, nodes[1].id)
        let before = r.editor.board
        r.down(80, from: 220)
        #expect(r.editor.board == before)
        r.down(80, from: 150)
        #expect(nodes.map { f.box($0.id).midY } == [80, 480])
        guard let line = r.editor.board.items.first(where: \.isConnector) else { return }
        r.editor.change { $0.items[$0.items.count - 1].meta.mapPart = MapPart(.earth, .solid) }
        r.lock(line.id)
        r.down(80, from: 150)
        #expect(nodes.map { f.box($0.id).midY } == [80, 480], "a locked line holds its map")
    }

    // MARK: The line

    @Test func theLineBeginsInTheMiddleAndGoesFromThingToThing() {
        _ = [f.note(0, 300), f.note(0, 100), f.note(200, 110)]
        r.editor.selection = []
        #expect(!r.c.stepRoomLine(forward: true), "there is no line yet")
        r.c.tool = .room
        #expect(r.c.press(.arrow(.right, shift: false, option: false), in: tableBox(0, 0, 80, 120)))
        #expect(r.c.roomLine?.place == at(40, 60) && r.c.roomLine?.way == .right)
        r.c.turnRoomLine(.down)
        r.c.placeRoomLine(in: tableBox(900, 900, 10, 10))
        var places: [Double?] = []
        for _ in 0..<3 {
            #expect(r.c.stepRoomLine(forward: true))
            places.append(r.c.roomLine?.place.y)
        }
        #expect(places == [95, 105, 295] && !r.c.stepRoomLine(forward: true))
        #expect(r.c.stepRoomLine(forward: false) && r.c.roomLine?.place.y == 105)
        #expect(r.c.stepRoomLine(forward: false) && r.c.roomLine?.place.y == 95)
    }

    @Test func beyondEverythingThereIsNothingToMove() {
        f.note(0, 0)
        let before = r.editor.revision
        r.down(100, from: 300)
        #expect(r.c.roomPlan?.isEmpty == true && r.editor.revision == before)
    }

    // MARK: The drag

    @Test func theFirstWayStaysTheWay() {
        let note = f.note(100, 100)
        r.c.tool = .room
        r.c.pointerDown(at: at(75, 75), time: 0)
        r.c.pointerMoved(to: at(115, 80), time: 0)
        #expect(r.c.roomLine?.way == .right && f.corner(note) == at(140, 100))
        #expect(r.c.roomPlan?.boxes == [tableBox(140, 100, 50, 50)], "shown where it is now")
        r.c.pointerMoved(to: at(115, 475), time: 0)
        #expect(f.corner(note) == at(140, 100))
        r.c.pointerUp(at: at(115, 475), time: 1)
    }

    @Test func aHandThatShakesMovesNothingHoweverCloseOneLooks() {
        let note = f.note(0, 100)
        func reach(_ zoom: Double, _ distance: Double) -> Double {
            r.c.viewport = Viewport(origin: .zero, zoom: zoom)
            r.c.tool = .room
            let start = at(-100 * zoom, 50 * zoom)
            r.c.pointerDown(at: start, time: 0)
            r.c.pointerMoved(to: start + at(0, distance), time: 0)
            r.c.pointerUp(at: start + at(0, distance), time: 1)
            defer { if f.corner(note).y != 100 { r.editor.undo() } }
            return f.corner(note).y - 100
        }
        #expect(reach(1, 5) == 0 && reach(1, 10) == 10)
        #expect(abs(reach(10, 10) - 1) < 1e-9 && reach(0.25, 6) == 0)
    }

    @Test func thereAndBackAgainIsNoStepToUndoWhateverRoundingMakesOfIt() {
        let ids = (0..<8).map { f.note(Double($0) * 60, 100.1 + Double($0) * 0.31) }
        let before = r.editor.board
        for distance in [100, 125.3, 99.9, 77.7] {
            r.drag(at(-75, 75), at(-75, 75 + distance), at(-75, 75))
            #expect(r.editor.board == before)
        }
        r.editor.undo()
        #expect(r.editor.item(ids[7]) == nil && r.editor.item(ids[6]) != nil)
    }
}
