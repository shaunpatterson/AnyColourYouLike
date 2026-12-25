import AnyColourCore
import PencilKit
import Testing

@testable import AnyColourCanvas

struct CompassInkTests {
    /// PencilKit draws a smooth curve near the points of a stroke rather than through them.
    @Test(arguments: [1.0, 50]) func theCircleOnScreenHasTheRadiusOfTheCompass(ratio: Double) throws {
        let controller = CanvasController(editor: Editor(board: Board(title: "")))
        controller.editor.setScale(BoardScale(unit: .millimeters, ratio: ratio))
        controller.toggleGeometry(.compass, in: nil)
        controller.setCompassRadius(try #require(controller.measuringScale.length("\(Int(50 * ratio)) mm")))
        controller.drawCircle()
        guard case .ink(let strokes) = controller.editor.board.items.first?.content,
            let place = controller.geometry?.place
        else {
            Issue.record("no circle")
            return
        }
        let millimeter = 72 / 25.4
        let path = strokes[0].pkStroke.path
        let radii = path.interpolatedPoints(by: .parametricStep(0.25)).map { point in
            Point(x: point.location.x, y: point.location.y).distance(to: place) / millimeter
        }
        #expect(radii.count > 500)
        #expect(radii.allSatisfy { abs($0 - 50) < 0.1 }, "\(radii.min() ?? 0) to \(radii.max() ?? 0)")
    }
}
