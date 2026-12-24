import AnyColourCore
import CoreGraphics

public extension Stroke {
    /// What the eraser leaves of the stroke; `nil` when that is nothing. The points stay as they were, so that the
    /// texture and the ends of what is left do not change: only the part that shows gets smaller.
    static let cutter: StrokeCutter = { stroke, mark in stroke.cut(by: mark) }

    private func cut(by mark: EraserMark) -> Stroke? {
        let toBoard = CGAffineTransform(
            a: transform.a, b: transform.b, c: transform.c, d: transform.d, tx: transform.tx, ty: transform.ty)
        // One squashed to nothing cannot be cut.
        guard abs(toBoard.a * toBoard.d - toBoard.b * toBoard.c) > 1e-12 else { return nil }
        let line = CGMutablePath()
        line.move(to: CGPoint(x: mark.from.x, y: mark.from.y))
        // A line of no length has no outline, round ends or not.
        line.addLine(to: CGPoint(x: mark.to.x + (mark.from == mark.to ? 1e-3 * mark.radius : 0), y: mark.to.y))
        let trace = line.copy(
            strokingWithWidth: 2 * mark.radius, lineCap: .round, lineJoin: .round, miterLimit: 1,
            transform: toBoard.inverted())
        let visible = shown
        // Whatever was there has been rubbed out before.
        if mask != nil, !visible.intersects(trace) { return self }
        let left = visible.subtracting(trace)
        var rest = self
        rest.mask = Mask(evenOdd: false, elements: left.elements)
        return left.isEmpty || !rest.isVisible ? nil : rest
    }

    /// The part of the stroke that shows, or all the room it may take up.
    private var shown: CGPath {
        if let mask { return CGPath.from(mask.elements).normalized(using: mask.evenOdd ? .evenOdd : .winding) }
        let reach = points.reduce(0) { max($0, $1.width, $1.height) } + 4
        let box = points.reduce(CGRect.null) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }
        return CGPath(rect: box.insetBy(dx: -reach, dy: -reach), transform: nil)
    }
}
