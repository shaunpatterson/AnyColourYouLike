import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

extension CanvasPainter {
    /// The set square, protractor or compass on the canvas, over everything on the board.
    static func paintGeometry(_ controller: CanvasController, dark: Bool, in context: CGContext) {
        guard let tool = controller.geometry else { return }
        let zoom = controller.viewport.zoom
        context.saveGState()
        // The axes of the tool, in view points.
        context.translateBy(x: tool.place.x, y: tool.place.y)
        context.scaleBy(x: 1 / zoom, y: 1 / zoom)
        context.rotate(by: tool.rotation)
        let drawing = GeometryDrawing(
            tool: tool, scale: controller.measuringScale, zoom: zoom, look: dark ? .dark : .light, context: context)
        switch tool.kind {
        case .setSquare45, .setSquare60: drawing.setSquare()
        case .protractor: drawing.protractor()
        case .compass:
            let ink = dark ? BoardRenderer.adapted(controller.inkColor) : controller.inkColor
            drawing.compass(ink, sweep: controller.compassAngle)
        }
        context.restoreGState()
    }
}
