import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// What the drawings of the geometry tools are put together from.
extension GeometryDrawing {
    private static let gripRadius = 13.0

    // MARK: Parts

    func fillBody() {
        guard let path = context.path else { return }
        context.setFillColor(look.body)
        context.fillPath()
        context.addPath(path)
        context.setStrokeColor(look.marks)
        context.setLineWidth(1.25)
        context.strokePath()
    }

    /// White on any board, like the handles of a selection.
    func grip(_ place: CGPoint) {
        let side = Self.gripRadius
        let disc = CGRect(x: place.x - side, y: place.y - side, width: 2 * side, height: 2 * side)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fillEllipse(in: disc)
        context.setStrokeColor(Self.accent)
        context.setLineWidth(2)
        context.strokeEllipse(in: disc)
    }

    func strokeSign() {
        context.setStrokeColor(Self.accent)
        context.setLineWidth(2)
        context.setLineCap(.round)
        context.strokePath()
        context.setLineCap(.butt)
    }

    /// `label` is where the angle is written, from the grip.
    func turnGrip(label place: CGPoint) {
        guard let middle = tool.grips(zoom: zoom).first(where: { $0.part == .turn })?.middle else { return }
        grip(at(middle.x, middle.y))
        context.addArc(
            center: at(middle.x, middle.y), radius: 6, startAngle: 0, endAngle: .pi * 1.5, clockwise: false)
        // The arc ends at its top, on its way to the right.
        context.addLines(between: [
            at(middle.x - 2.5, middle.y - 9.5), at(middle.x + 1, middle.y - 6), at(middle.x - 2.5, middle.y - 2.5),
        ])
        strokeSign()
        plate(
            tool.turned.formatted(.number.precision(.fractionLength(0...1))) + "°",
            at: at(middle.x + place.x, middle.y + place.y), size: 13)
    }

    // MARK: Words

    /// Words that stay upright on screen, over whatever is under them.
    func plate(_ words: String, at place: CGPoint, size: Double) {
        write(words, at: place, size: size, turn: tool.rotation, plate: look.plate)
    }

    func label(_ words: String, at place: CGPoint, size: Double, turn degrees: Double) {
        write(words, at: place, size: size, turn: -degrees * .pi / 180, plate: nil)
    }

    func label(_ words: String, at place: CGPoint, size: Double) {
        write(words, at: place, size: size, turn: tool.rotation, plate: nil)
    }

    /// `turn` is how far to turn back, clockwise.
    private func write(_ words: String, at place: CGPoint, size: Double, turn: Double, plate: CGColor?) {
        let line = MarkLine(words, size: size, color: look.marks)
        context.saveGState()
        context.translateBy(x: place.x, y: place.y)
        context.rotate(by: -turn)
        if let plate {
            let box = CGRect(x: -line.width / 2, y: -size / 2, width: line.width, height: size)
                .insetBy(dx: -size * 0.3, dy: -size * 0.2)
            context.setFillColor(plate)
            context.addPath(CGPath(roundedRect: box, cornerWidth: size / 4, cornerHeight: size / 4, transform: nil))
            context.fillPath()
        }
        line.draw(in: context)
        context.restoreGState()
    }
}
