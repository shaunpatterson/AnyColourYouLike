import Foundation

extension PathElement {
    func mapped(_ transform: (Point) -> Point) -> PathElement {
        func at(_ x: Double, _ y: Double) -> Point { transform(Point(x: x, y: y)) }
        switch self {
        case .move(let x, let y):
            let p = at(x, y)
            return .move(x: p.x, y: p.y)
        case .line(let x, let y):
            let p = at(x, y)
            return .line(x: p.x, y: p.y)
        case .quad(let cx, let cy, let x, let y):
            let (c, p) = (at(cx, cy), at(x, y))
            return .quad(cx: c.x, cy: c.y, x: p.x, y: p.y)
        case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
            let (a, b, p) = (at(c1x, c1y), at(c2x, c2y), at(x, y))
            return .cubic(c1x: a.x, c1y: a.y, c2x: b.x, c2y: b.y, x: p.x, y: p.y)
        case .close: return .close
        }
    }

    /// The control points and end point.
    var controls: [Point] {
        let values = coordinates
        return stride(from: 0, to: values.count - 1, by: 2).map { Point(x: values[$0], y: values[$0 + 1]) }
    }
}

extension [PathElement] {
    /// The separate outlines, leaving out any that draw nothing.
    var subpaths: [[PathElement]] {
        var result: [[PathElement]] = []
        var current: [PathElement] = []
        var start = PathElement.move(x: 0, y: 0)
        func finish() {
            if current.contains(where: { $0.controls.isEmpty == false && $0 != start }) { result.append(current) }
            current = []
        }
        for element in self {
            switch element {
            case .move:
                finish()
                start = element
                current = [element]
            case .close:
                current.append(element)
                finish()
            case .line, .quad, .cubic:
                // Drawing straight after a close carries on from where that outline began.
                if current.isEmpty { current = [start] }
                current.append(element)
            }
        }
        finish()
        return result
    }

    /// A point on the curve with these controls, by De Casteljau's way.
    static func point(at t: Double, of controls: [Point]) -> Point {
        var points = controls
        while points.count > 1 {
            points = zip(points, points.dropFirst()).map { a, b in
                Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
        }
        return points[0]
    }

    /// The box round the drawn outline; curves are sampled, as control points lie outside them.
    var bounds: Rect {
        var last = Point.zero
        var box: Rect?
        for element in self {
            let controls = element.controls
            guard let end = controls.last else { continue }
            let steps = controls.count > 1 ? 32 : 1
            for step in 1...steps {
                let drawn = Self.point(at: Double(step) / Double(steps), of: [last] + controls)
                let p = if case .move = element { end } else { drawn }
                box = box.map { $0.union(Rect(p, p)) } ?? Rect(p, p)
            }
            last = end
        }
        return box ?? Rect(x: 0, y: 0, width: 0, height: 0)
    }
}
