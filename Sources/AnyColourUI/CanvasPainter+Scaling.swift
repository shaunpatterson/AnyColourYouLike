import AnyColourCanvas
import AnyColourCore
import CoreGraphics

extension CanvasPainter {
    private static let ring = 13.0

    /// The two points on a picture whose scale is being set, over everything on the board.
    static func paintScaling(_ controller: CanvasController, in context: CGContext) {
        guard let points = controller.scalePoints else { return }
        let point = 1 / controller.viewport.zoom
        let places = [points.first, points.second].map { CGPoint(x: $0.x, y: $0.y) }
        let apart = points.first.distance(to: points.second)
        // The line ends at the rings, to leave open what they are put on.
        let share = apart > 0 ? min(0.5, ring * point / apart) : 0.5
        let along = points.second - points.first
        let ends = [share, 1 - share].map {
            CGPoint(x: points.first.x + along.x * $0, y: points.first.y + along.y * $0)
        }
        context.saveGState()
        // White under the color, to be seen on any picture.
        for (color, width) in [(CGColor(gray: 1, alpha: 0.9), 5.0), (RGBA.blue.cgColor, 2)] {
            context.setStrokeColor(color)
            context.setLineWidth(width * point)
            context.strokeLineSegments(between: ends)
            for place in places {
                context.strokeEllipse(
                    in: CGRect(origin: place, size: .zero).insetBy(dx: -ring * point, dy: -ring * point))
            }
        }
        context.setFillColor(RGBA.red.cgColor)
        for place in places {
            context.fillEllipse(in: CGRect(origin: place, size: .zero).insetBy(dx: -2 * point, dy: -2 * point))
        }
        context.restoreGState()
    }
}
