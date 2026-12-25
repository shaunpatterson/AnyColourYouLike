import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Draws one geometry tool in view points along its own axes.
struct GeometryDrawing {
    struct Look {
        let body: CGColor
        let marks: CGColor
        let plate: CGColor

        static let light = Self(
            body: RGBA(r: 0.78, g: 0.88, b: 1, a: 0.5).cgColor, marks: RGBA(r: 0.06, g: 0.2, b: 0.42).cgColor,
            plate: RGBA(r: 1, g: 1, b: 1, a: 0.9).cgColor)
        static let dark = Self(
            body: RGBA(r: 0.3, g: 0.45, b: 0.65, a: 0.45).cgColor, marks: RGBA(r: 0.86, g: 0.93, b: 1).cgColor,
            plate: RGBA(r: 0.1, g: 0.15, b: 0.22, a: 0.9).cgColor)
    }

    static let accent = RGBA.blue.cgColor
    /// Marks no nearer together than this, and every tenth has a number.
    private static let pitch = 5.0

    let tool: GeometryTool
    let scale: BoardScale
    let zoom: Double
    let look: Look
    let context: CGContext

    func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    /// `degrees` from the baseline, anticlockwise.
    private func onCircle(_ degrees: Double, _ radius: Double) -> CGPoint {
        at(radius * cos(degrees * .pi / 180), -radius * sin(degrees * .pi / 180))
    }

    // MARK: Set square

    func setSquare() {
        let corners = tool.corners
        let (base, side) = (corners[1].x, -corners[2].y)
        context.addLines(between: corners.map { at($0.x, $0.y) })
        context.closePath()
        fillBody()
        // How deep the triangle is at a mark along one edge, which keeps marks inside it.
        ruler(length: base) { along in
            side * (1 - along / base)
        } place: { along, depth in
            at(along, -depth)
        }
        ruler(length: side) { along in
            base * (1 - along / side)
        } place: { along, depth in
            at(depth, -along)
        }
        label(scale.unit.symbol, at: at(26, -26), size: 11)
        turnGrip(label: at(0, -28))
    }

    /// Marks along an edge that begins at the right angle, in round numbers of the board's units.
    private func ruler(length: Double, depth: (Double) -> Double, place: (Double, Double) -> CGPoint) {
        let step = scale.spacing(least: Self.pitch / zoom)
        context.setStrokeColor(look.marks)
        context.setLineWidth(1)
        for i in 1...max(1, Int(length / (step * zoom))) {
            let along = Double(i) * step * zoom
            let tick = i.isMultiple(of: 10) ? 13.0 : i.isMultiple(of: 5) ? 9 : 5
            guard depth(along) > tick + 3 else { return }
            context.strokeLineSegments(between: [place(along, 0), place(along, tick)])
            // Room for the number too.
            if i.isMultiple(of: 10), depth(along) > 50 {
                label(scale.number(Double(i) * step, .current), at: place(along, 24), size: 11)
            }
        }
    }

    // MARK: Protractor

    func protractor() {
        let radius = GeometryTool.protractorRadius
        context.move(to: at(radius, 0))
        context.addArc(center: .zero, radius: radius, startAngle: 0, endAngle: -.pi, clockwise: true)
        context.closePath()
        fillBody()
        context.setStrokeColor(look.marks)
        for degrees in 0...180 {
            let tick = degrees.isMultiple(of: 10) ? 15.0 : degrees.isMultiple(of: 5) ? 11 : 6
            context.setLineWidth(degrees.isMultiple(of: 10) ? 1.25 : 0.75)
            context.strokeLineSegments(between: [
                onCircle(Double(degrees), radius), onCircle(Double(degrees), radius - tick),
            ])
            // Those at the ends would hang over the baseline.
            if degrees.isMultiple(of: 10), 1..<180 ~= degrees {
                label("\(degrees)", at: onCircle(Double(degrees), radius - 25), size: 11, turn: 90 - Double(degrees))
            }
        }
        arm()
        context.setStrokeColor(look.marks)
        context.setLineWidth(1)
        context.strokeLineSegments(between: [at(-136, 0), at(-136, 36)])
        turnGrip(label: at(38, 0))
    }

    private func arm() {
        let tip = tool.grips(zoom: zoom)[0].middle
        context.setStrokeColor(Self.accent)
        context.setLineWidth(2.5)
        context.strokeLineSegments(between: [.zero, at(tip.x, tip.y)])
        context.addArc(
            center: .zero, radius: 26, startAngle: 0, endAngle: -tool.arm * .pi / 180, clockwise: true)
        context.strokePath()
        grip(at(tip.x, tip.y))
        // In the wider part, where the arm does not cross it.
        let middle = tool.arm >= 90 ? tool.arm / 2 : (tool.arm + 180) / 2
        plate(
            tool.arm.formatted(.number.precision(.fractionLength(0...1))) + "°", at: onCircle(middle, 80), size: 24)
    }

    // MARK: Compass

    /// `sweep` is how much of the circle is being drawn, in degrees.
    func compass(_ ink: RGBA, sweep: Double?) {
        let end = tool.radius * zoom
        context.setStrokeColor(look.marks)
        context.setLineWidth(1)
        context.setLineDash(phase: 0, lengths: [4, 6])
        context.strokeEllipse(in: CGRect(x: -end, y: -end, width: 2 * end, height: 2 * end))
        context.setLineDash(phase: 0, lengths: [])
        let bar = CGRect(x: -7, y: -7, width: end + GeometryTool.openingReach + 7, height: 14)
        context.addPath(CGPath(roundedRect: bar, cornerWidth: 7, cornerHeight: 7, transform: nil))
        fillBody()
        // The needle.
        context.setFillColor(look.marks)
        context.fillEllipse(in: CGRect(x: -3, y: -3, width: 6, height: 6))
        context.setLineWidth(1.5)
        context.setStrokeColor(look.marks)
        context.strokeEllipse(in: CGRect(x: -11, y: -11, width: 22, height: 22))
        // Where the pen touches the board.
        context.strokeLineSegments(between: [at(end, -12), at(end, 12)])
        for (part, middle) in tool.grips(zoom: zoom) {
            grip(at(middle.x, middle.y))
            if part == .pen { dot(ink, at: at(middle.x, middle.y)) } else { arrows(at(middle.x, middle.y)) }
        }
        let words = scale.text(tool.radius) + (sweep.map { ", \(Int($0.rounded()))°" } ?? "")
        plate(words, at: at(min(end / 2, 150), -30), size: 16)
    }

    private func dot(_ ink: RGBA, at place: CGPoint) {
        context.setFillColor(ink.cgColor)
        context.fillEllipse(in: CGRect(x: place.x - 6, y: place.y - 6, width: 12, height: 12))
        context.setStrokeColor(RGBA.gray.cgColor)
        context.setLineWidth(1)
        context.strokeEllipse(in: CGRect(x: place.x - 6, y: place.y - 6, width: 12, height: 12))
    }

    /// Open and closed.
    private func arrows(_ place: CGPoint) {
        for way in [-1.0, 1] {
            context.addLines(between: [
                at(place.x + way * 3, place.y - 4), at(place.x + way * 7, place.y), at(place.x + way * 3, place.y + 4),
            ])
        }
        strokeSign()
    }
}
