import Foundation
import Testing

@testable import AnyColourCore

/// What fingers, a hand and the Pencil do on a tool.
extension GeometryTouchTests {
    @Test(arguments: [Tool.select, .pen, .hand, .eraser], [true, false])
    func oneFingerMovesTheToolAndNotTheBoard(tool: Tool, fingerDraws: Bool) {
        let r = TouchReplay(tool)
        r.settings.fingerDraws = fingerDraws
        lay(.setSquare45, r.controller)
        r.down("finger", at: 0, x: 440, y: 300)
        r.move("finger", by: Point(x: 60, y: 40), at: 0.3)
        r.up("finger", at: 0.4)
        #expect(r.controller.geometry?.place == Point(x: 460, y: 440))
        #expect(r.origin == .zero && r.editor.board.items.isEmpty)
        #expect(r.requests.contains(.dropFingerInk) == (tool == .pen), "PencilKit has seen the finger too")
        #expect(r.requests.contains(.takeFocus) == (tool != .pen), "the pens stay in sight")
        r.down("finger", at: 2, x: 100, y: 100)
        r.move("finger", by: Point(x: 60, y: 40), at: 2.3)
        r.up("finger", at: 2.4)
        #expect(r.controller.geometry?.place == Point(x: 460, y: 440), "beside the tool it does what it always did")
    }

    @Test func aFingerThatDrawsFollowsTheEdgeWhenItLandsNearIt() {
        let r = TouchReplay(.pen)
        r.settings.fingerDraws = true
        lay(.setSquare45, r.controller)
        let near = Point(x: 500, y: 395)
        #expect(r.controller.role(pencil: false, at: near, r.settings) == .ink)
        #expect(r.controller.role(pencil: false, at: Point(x: 440, y: 340), r.settings) == .tool)
        r.settings.fingerDraws = false
        #expect(r.controller.role(pencil: false, at: near, r.settings) == .tool)
    }

    @Test func thePencilAlwaysDrawsButTakesTheCompassByItsPen() throws {
        let r = TouchReplay(.pen)
        for kind in GeometryTool.Kind.allCases {
            lay(kind, r.controller)
            for (part, middle) in try #require(r.controller.geometry).grips(zoom: 1) {
                let place = Point(x: 400 + middle.x, y: 400 + middle.y)
                #expect(r.controller.role(pencil: true, at: place, r.settings) == (part == .pen ? .tool : .ink))
            }
            #expect(r.controller.role(pencil: true, at: Point(x: 405, y: 390), r.settings) == .ink)
        }
        r.controller.setCompassRadius(100)
        r.down("pencil", at: 0, x: 500, y: 400)
        r.move("pencil", by: Point(x: -100, y: 100), at: 0.3)
        r.up("pencil", at: 0.4)
        #expect(r.editor.board.items.count == 1 && r.editor.board.items[0].isInk)
        // With another tool it does what that is for, on the tool as elsewhere.
        r.controller.tool = .eraser
        r.down("pencil", at: 1, x: 400, y: 400)
        r.move("pencil", by: Point(x: 0, y: 100), at: 1.3)
        r.up("pencil", at: 1.4)
        #expect(r.controller.geometry?.place == Point(x: 400, y: 400) && r.editor.board.items.isEmpty)
    }

    @Test(arguments: [Tool.select, .pen]) func twoFingersTurnTheToolBetweenThemAndLeaveTheBoard(tool: Tool) throws {
        let r = TouchReplay(tool)
        lay(.protractor, r.controller)
        // Either side of a point in the protractor, a hand's width apart.
        r.down("thumb", "finger", at: 0, x: 300, y: 340)
        // Half a turn of a right angle, about the middle.
        let turned = [Point(x: 300, y: 340), Point(x: 500, y: 340)]
            .map { $0.rotated(by: -.pi / 180 * 44, around: Point(x: 400, y: 340)) }
        r.move(
            [("thumb", turned[0] - Point(x: 300, y: 340)), ("finger", turned[1] - Point(x: 500, y: 340))], at: 0.5)
        let place = try #require(r.controller.geometry)
        #expect(abs(place.turned - 45) < 1e-6, "caught")
        let corner = Point(x: 400, y: 400).rotated(by: -.pi / 4, around: Point(x: 400, y: 340))
        #expect(place.place.distance(to: corner) < 0.01)
        r.move("thumb", "finger", by: Point(x: 50, y: 0), at: 0.8)
        r.up("thumb", "finger", at: 0.9)
        #expect(abs((r.controller.geometry?.place.x ?? 0) - place.place.x - 50) < 0.01)
        #expect(r.zoom == 1 && r.origin == .zero && !r.requests.contains(.pinching))
        #expect(r.editor.board.items.isEmpty && !r.editor.canUndo)
        // Beside it they scroll the board as ever.
        r.down("thumb", "finger", at: 3, x: 50, y: 700)
        r.move("thumb", "finger", by: Point(x: 0, y: -60), at: 3.3)
        r.up("thumb", "finger", at: 3.4)
        #expect(r.origin.distance(to: Point(x: 0, y: 48)) < 1e-6)
        #expect(abs((r.controller.geometry?.turned ?? 0) - 45) < 1e-6)
    }

    @Test func aHandThatLandsBeforeThePencilMovesNothing() {
        let r = TouchReplay(.select)
        lay(.setSquare60, r.controller)
        r.down("hand", at: 0, x: 440, y: 360)
        r.move("hand", by: Point(x: 20, y: 5), at: 0.2)
        #expect(r.controller.geometry?.place != Point(x: 400, y: 400))
        r.down("pencil", at: 0.3, x: 200, y: 200)
        #expect(r.controller.geometry?.place == Point(x: 400, y: 400))
    }

    @Test func tappingTwiceOnAToolOpensNothingUnderIt() {
        let r = TouchReplay(.select)
        r.note(400, 300)
        lay(.setSquare45, r.controller)
        for (time, taps) in [(0.0, 1), (0.2, 2)] {
            r.down("finger", at: time, x: 440, y: 340)
            r.up("finger", at: time + 0.05, taps: taps)
        }
        #expect(r.controller.editingItem == nil && r.editor.selection.isEmpty && r.editor.board.items.count == 1)
    }
}
