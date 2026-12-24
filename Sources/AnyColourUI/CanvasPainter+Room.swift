import AnyColourCanvas
import AnyColourCore
import CoreGraphics

extension CanvasPainter {
    private static let lineWidth = 3.0
    /// The arrows on the line, in view points.
    private static let arrow = 9.0

    /// The line of Make Room, what will move with it, and the room made so far. Locked things have broken outlines.
    static func paintRoom(_ controller: CanvasController, _ visible: Rect, in context: CGContext) {
        guard let start = controller.roomLine, let plan = controller.roomPlan else { return }
        let point = 1 / controller.viewport.zoom
        let accent = RGBA.blue.cgColor
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(accent)
        context.setFillColor(accent.copy(alpha: 0.12) ?? accent)
        context.setLineWidth(1.5 * point)
        for box in plan.boxes where box.intersects(visible) {
            let rect = box.insetBy(-3 * point).cgRect
            context.fill(rect)
            context.stroke(rect)
        }
        context.setStrokeColor(RGBA.gray.cgColor)
        context.setLineDash(phase: 0, lengths: [6 * point, 4 * point])
        for box in plan.lockedBoxes where box.intersects(visible) {
            context.stroke(box.insetBy(-3 * point).cgRect)
        }
        context.setLineDash(phase: 0, lengths: [])

        let area = controller.roomPage?.frame ?? visible
        let shift = controller.roomShift
        let place = start.place
        // The room made is a band; where things come closer there is only the line that goes with them.
        let line =
            start.way == .down
            ? Rect(x: area.x, y: place.y + min(0, shift), width: area.width, height: max(0, shift))
            : Rect(x: place.x + min(0, shift), y: area.y, width: max(0, shift), height: area.height)
        context.setFillColor(RGBA.orange.cgColor.copy(alpha: 0.2) ?? accent)
        context.fill(line.cgRect)
        context.setStrokeColor(RGBA.orange.cgColor)
        context.setLineWidth(lineWidth * point)
        context.stroke(line.cgRect)
        paintArrows(
            at: Point(x: max(line.minX, min(line.maxX, place.x)), y: max(line.minY, min(line.maxY, place.y))),
            start.way, point, in: context)
    }

    /// Two triangles that point away from the line.
    private static func paintArrows(at place: Point, _ way: RoomLine.Way, _ point: Double, in context: CGContext) {
        context.setFillColor(RGBA.orange.cgColor)
        let size = arrow * point
        for side in [-1.0, 1] {
            let corners = [(size, 0.5), (-size, 0.5), (0, 1.5)].map { across, along in
                let far = side * along * size
                return way == .down
                    ? CGPoint(x: place.x + across, y: place.y + far) : CGPoint(x: place.x + far, y: place.y + across)
            }
            context.addLines(between: corners)
            context.closePath()
        }
        context.fillPath()
    }
}
