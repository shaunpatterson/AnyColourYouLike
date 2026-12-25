import Foundation
import Testing

@testable import AnyColourCore

/// Putting the two points on a picture, by hand and without one.
struct ScaleMarkingTests {
    private let settings = TouchSettings(pencilDraws: true, fingerDraws: true, oneFingerScrolls: true, tapsUndo: true)

    private func marking(
        _ frame: Rect = Rect(x: 0, y: 0, width: 400, height: 200), in view: Rect? = nil
    ) -> (c: CanvasController, picture: UUID) {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        let id = c.editor.insert(.picture(Picture(frame: frame, asset: "map")))
        c.beginScaling(proportions: 2, in: view)
        return (c, id)
    }

    @Test func aPointIsDraggedWithoutJumpingAndNothingElseMoves() throws {
        let (c, id) = marking()
        c.viewport.zoom = 2
        #expect(try #require(c.scalePoints).first == Point(x: 100, y: 100))
        // A little beside its middle.
        c.pointerDown(at: Point(x: 206, y: 204), time: 0)
        c.pointerMoved(to: Point(x: 246, y: 104), time: 0.1)
        c.pointerUp(at: Point(x: 246, y: 104), time: 0.2)
        #expect(try #require(c.scalePoints) == (Point(x: 120, y: 50), Point(x: 300, y: 100)))
        // Anywhere else scrolls the board.
        c.pointerDown(at: Point(x: 400, y: 50), time: 1)
        c.pointerMoved(to: Point(x: 380, y: 60), time: 1.1)
        c.pointerUp(at: Point(x: 380, y: 60), time: 1.2)
        #expect(c.viewport.origin == Point(x: 10, y: -5) && c.editor.selection.isEmpty)
        #expect(c.editor.item(id)?.frame == Rect(x: 0, y: 0, width: 400, height: 200))
        c.cancelScaling()
        #expect(c.scalePoints == nil && c.editor.selection == [id])
        c.editor.undo()
        #expect(c.editor.board.items.isEmpty, "nothing was changed")
    }

    @Test func aPointStaysOnThePicture() throws {
        let (c, _) = marking()
        c.moveScalePoint(.second, by: Point(x: 900, y: -900))
        #expect(try #require(c.scalePoints).second == Point(x: 400, y: 0))
        c.moveScalePoint(.first, by: Point(x: 900, y: -900))
        #expect(!c.canFinishScaling(meters: 5), "both are in one place")
        c.finishScaling(meters: 5, unit: .meters)
        #expect(c.scaling != nil && c.editor.board.grounds.isEmpty)
        c.moveScalePoint(.first, by: Point(x: -100, y: 0))
        #expect(c.canFinishScaling(meters: 5) && !c.canFinishScaling(meters: 1e12) && !c.canFinishScaling(meters: 0))
    }

    @Test func thePointsBeginWhereTheyAreSeen() throws {
        let c = marking(
            Rect(x: 0, y: 0, width: 4_000, height: 2_000), in: Rect(x: 100, y: 100, width: 200, height: 100)
        ).c
        #expect(try #require(c.scalePoints) == (Point(x: 150, y: 150), Point(x: 250, y: 150)))
        let away = marking(in: Rect(x: 9_000, y: 0, width: 100, height: 100)).c
        #expect(try #require(away.scalePoints) == (Point(x: 100, y: 100), Point(x: 300, y: 100)))
    }

    @Test func aFingerOrThePencilMovesAPoint() throws {
        for kind in [TouchGuard.Kind.finger, .pencil] {
            let (c, _) = marking()
            #expect(c.role(pencil: true, at: Point(x: 200, y: 20), settings) == .tool, "the Pencil does not write now")
            func touch(_ id: Int, _ kind: TouchGuard.Kind, _ phase: TouchGuard.Phase, _ x: Double, _ time: Double) {
                _ = c.touch(
                    [
                        TouchGuard.Touch(
                            id: id, kind: kind, phase: phase, place: Point(x: x, y: 100), time: time, radius: 5)
                    ],
                    settings: settings, date: time)
            }
            touch(1, kind, .down, 112, 0)
            touch(1, kind, .moved, 142, 0.3)
            touch(1, kind, .moved, 162, 0.4)
            touch(1, kind, .up, 162, 0.5)
            #expect(try #require(c.scalePoints).first == Point(x: 150, y: 100))
            #expect(c.editor.board.items.count == 1)
        }
    }

    @Test func twoFingersZoomAndAHandBeforeThePencilMovesNothing() throws {
        let r = TouchReplay(.select)
        r.editor.insert(.picture(Picture(frame: Rect(x: 200, y: 200, width: 400, height: 200), asset: "map")))
        r.controller.beginScaling(proportions: 2)
        let places = try #require(r.controller.scalePoints)
        // Both land on a point.
        r.down("thumb", "finger", at: 0, x: places.first.x, y: places.first.y)
        r.move([("thumb", Point(x: -50, y: 0)), ("finger", Point(x: 50, y: 0))], at: 0.5)
        r.up("thumb", "finger", at: 0.6)
        #expect(r.zoom > 1)
        #expect(try #require(r.controller.scalePoints) == places)
        let point = r.controller.viewport.toView(places.first)
        r.down("hand", at: 2, x: point.x, y: point.y)
        r.move("hand", by: Point(x: 30, y: 5), at: 2.2)
        #expect(try #require(r.controller.scalePoints).first != places.first)
        r.down("pencil", at: 2.3, x: 20, y: 20)
        #expect(try #require(r.controller.scalePoints) == places)
    }

    @Test func otherThingsPutThePointsAway() {
        let (c, id) = marking()
        c.toggleGeometry(.protractor, in: nil)
        #expect(c.scaling == nil && c.geometry != nil)
        c.beginScaling(proportions: nil)
        #expect(c.scaling != nil && c.geometry == nil)
        c.tool = .pen
        #expect(c.scaling == nil)
        c.tool = .select
        c.editor.selection = [id]
        c.beginScaling(proportions: .nan)
        c.isReading = true
        #expect(c.scaling == nil)
        c.beginScaling(proportions: 1)
        #expect(c.scaling == nil, "nothing changes while reading")
    }

    @Test func thePictureMayGoMeanwhile() {
        let (c, id) = marking()
        c.editor.change { $0.items.removeAll() }
        #expect(c.scalePoints == nil && c.markedLength == nil && c.markedText(in: .meters).isEmpty)
        c.moveScalePoint(.first, by: Point(x: 1, y: 1))
        c.finishScaling(meters: 5, unit: .meters)
        c.pointerDown(at: Point(x: 100, y: 100), time: 0)
        c.pointerUp(at: Point(x: 100, y: 100), time: 0.1)
        c.cancelScaling()
        #expect(c.scaling == nil && !c.editor.selection.contains(id))
        c.editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 10, height: 10))))
        c.beginScaling(proportions: 1)
        #expect(c.scaling == nil, "a note has no scale")
    }

    @Test func aScaleThatIsThereMeasuresUntilItIsSetAnew() throws {
        let (c, id) = marking()
        c.editor.setScale(BoardScale(unit: .feet))
        #expect(c.markedUnit == .feet && c.markedText(in: .feet).isEmpty)
        c.finishScaling(meters: 500, unit: .meters)
        c.editor.setScaleBar(.topRight, of: id)
        c.beginScaling(proportions: 2)
        let locale = Locale(identifier: "en_US")
        #expect(c.markedUnit == .meters && c.markedText(in: .kilometers, locale: locale) == "0.5")
        c.moveScalePoint(.second, by: Point(x: -100, y: 0))
        let length = try #require(c.markedLength)
        #expect(abs(length - 250) < 0.001)
        c.finishScaling(meters: 1_000, unit: .kilometers)
        guard case .picture(let picture) = c.editor.item(id)?.content else { return }
        #expect(picture.scale == PictureScale(width: 4_000, height: 2_000, unit: .kilometers, bar: .topRight))
    }
}
