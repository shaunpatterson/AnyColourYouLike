import AnyColourCanvas
import AnyColourCore
import CoreGraphics

extension CanvasPainter {
    /// The words picked on a PDF page, with a knob at either end, and the passage somebody has just gone to.
    static func paintPassages(_ controller: CanvasController, in context: CGContext) {
        let unit = 1 / controller.viewport.zoom
        func fill(_ marks: [[Point]], _ color: RGBA) {
            context.setFillColor(color.cgColor)
            for corners in marks {
                context.addLines(between: corners.map { CGPoint(x: $0.x, y: $0.y) })
                context.closePath()
                context.fillPath()
            }
        }
        if let spotlight = controller.spotlight {
            var color = RGBA.orange
            color.a = 0.4
            fill(spotlight.marks, color)
        }
        guard let ends = controller.passageEnds else { return }
        var color = RGBA.blue
        color.a = 0.3
        fill(controller.passageMarks, color)
        for end in [ends.start, ends.end] {
            let radius = 6 * unit
            let knob = CGRect(x: end.x - radius, y: end.y - radius, width: 2 * radius, height: 2 * radius)
            context.setFillColor(RGBA.blue.cgColor)
            context.fillEllipse(in: knob)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fillEllipse(in: knob.insetBy(dx: 2 * unit, dy: 2 * unit))
        }
    }
}
