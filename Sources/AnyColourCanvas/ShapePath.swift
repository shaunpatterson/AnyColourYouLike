import AnyColourCore
import CoreGraphics
import Foundation

public enum ShapeOperation: CaseIterable, Sendable { case unite, intersect, subtract, exclude }

public extension Shape {
    /// The outline in board coordinates.
    var cgPath: CGPath {
        let upright = uprightPath
        guard flipHorizontal == true || flipVertical == true else { return upright }
        var mirror = CGAffineTransform(translationX: frame.midX, y: frame.midY)
            .scaledBy(x: flipHorizontal == true ? -1 : 1, y: flipVertical == true ? -1 : 1)
            .translatedBy(x: -frame.midX, y: -frame.midY)
        return upright.copy(using: &mirror) ?? upright
    }

    private var uprightPath: CGPath {
        // A frame is a plain box, whatever a file says.
        if container == true { return CGPath(rect: frame.cgRect, transform: nil) }
        // Corners stay circular however the box is stretched, so this one is built at full size.
        if kind == .roundedRectangle {
            let radius = min(frame.width, frame.height) * 0.12
            return CGPath(roundedRect: frame.cgRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        }
        let unit = unitPath
        var transform = CGAffineTransform(a: frame.width, b: 0, c: 0, d: frame.height, tx: frame.x, ty: frame.y)
        return unit.copy(using: &transform) ?? unit
    }

    private var unitPath: CGPath {
        let box = CGRect(x: 0, y: 0, width: 1, height: 1)
        let path = CGMutablePath()
        func polygon(_ points: [(Double, Double)]) {
            path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
        }
        func regular(_ sides: Int, inner: Double = 1) {
            let count = inner < 1 ? sides * 2 : sides
            polygon(
                (0..<count).map { i in
                    let angle = Double(i) / Double(count) * 2 * .pi - .pi / 2
                    let radius = (i.isMultiple(of: 2) || inner == 1) ? 0.5 : 0.5 * inner
                    return (0.5 + radius * cos(angle), 0.5 + radius * sin(angle))
                })
        }
        switch kind {
        case .rectangle, .roundedRectangle: path.addRect(box)
        case .ellipse: path.addEllipse(in: box)
        case .triangle: polygon([(0.5, 0), (1, 1), (0, 1)])
        case .rightTriangle: polygon([(0, 0), (1, 1), (0, 1)])
        case .diamond: polygon([(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)])
        case .pentagon: regular(5)
        case .hexagon: regular(6)
        case .octagon: regular(8)
        case .star: regular(5, inner: 0.45)
        case .arrowRight: polygon([(0, 0.3), (0.6, 0.3), (0.6, 0), (1, 0.5), (0.6, 1), (0.6, 0.7), (0, 0.7)])
        case .arrowLeft: polygon([(1, 0.3), (0.4, 0.3), (0.4, 0), (0, 0.5), (0.4, 1), (0.4, 0.7), (1, 0.7)])
        case .doubleArrow:
            polygon([
                (0, 0.5), (0.3, 0), (0.3, 0.3), (0.7, 0.3), (0.7, 0), (1, 0.5), (0.7, 1), (0.7, 0.7),
                (0.3, 0.7), (0.3, 1),
            ])
        case .speechBubble:
            polygon([(0, 0), (1, 0), (1, 0.75), (0.4, 0.75), (0.15, 1), (0.2, 0.75), (0, 0.75)])
        case .heart:
            path.move(to: CGPoint(x: 0.5, y: 1))
            path.addCurve(
                to: CGPoint(x: 0.5, y: 0.25), control1: CGPoint(x: -0.3, y: 0.45),
                control2: CGPoint(x: 0.15, y: -0.2))
            path.addCurve(
                to: CGPoint(x: 0.5, y: 1), control1: CGPoint(x: 0.85, y: -0.2), control2: CGPoint(x: 1.3, y: 0.45))
            path.closeSubpath()
        case .plus:
            polygon([
                (0.35, 0), (0.65, 0), (0.65, 0.35), (1, 0.35), (1, 0.65), (0.65, 0.65), (0.65, 1), (0.35, 1),
                (0.35, 0.65), (0, 0.65), (0, 0.35), (0.35, 0.35),
            ])
        case .parallelogram: polygon([(0.25, 0), (1, 0), (0.75, 1), (0, 1)])
        case .trapezoid: polygon([(0.2, 0), (0.8, 0), (1, 1), (0, 1)])
        case .custom: return CGPath.from(self.path ?? [])
        }
        return path
    }
}

extension CGPath {
    static func from(_ elements: [PathElement]) -> CGPath {
        let path = CGMutablePath()
        for element in elements {
            switch element {
            case .move(let x, let y): path.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y): path.addLine(to: CGPoint(x: x, y: y))
            case .quad(let cx, let cy, let x, let y):
                path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
                path.addCurve(
                    to: CGPoint(x: x, y: y), control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y))
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    var elements: [PathElement] {
        var result: [PathElement] = []
        applyWithBlock { pointer in
            let e = pointer.pointee
            let p = e.points
            switch e.type {
            case .moveToPoint: result.append(.move(x: p[0].x, y: p[0].y))
            case .addLineToPoint: result.append(.line(x: p[0].x, y: p[0].y))
            case .addQuadCurveToPoint: result.append(.quad(cx: p[0].x, cy: p[0].y, x: p[1].x, y: p[1].y))
            case .addCurveToPoint:
                result.append(.cubic(c1x: p[0].x, c1y: p[0].y, c2x: p[1].x, c2y: p[1].y, x: p[2].x, y: p[2].y))
            case .closeSubpath: result.append(.close)
            @unknown default: break
            }
        }
        return result
    }
}

public extension Editor {
    /// Replaces the selected shapes with their boolean combination, styled like the back-most one.
    func combine(_ operation: ShapeOperation) {
        let shapes: [(id: UUID, shape: Shape)] = selectedItems.compactMap { item in
            guard !item.locked, !item.isContainer, item.plot == nil, case .shape(let shape) = item.content
            else { return nil }
            return (item.id, shape)
        }
        guard shapes.count > 1 else { return }
        let path = shapes.dropFirst().reduce(shapes[0].shape.cgPath) { path, next in
            switch operation {
            case .unite: path.union(next.shape.cgPath)
            case .intersect: path.intersection(next.shape.cgPath)
            case .subtract: path.subtracting(next.shape.cgPath)
            case .exclude: path.symmetricDifference(next.shape.cgPath)
            }
        }
        let box = path.boundingBoxOfPath
        guard !path.isEmpty, box.width > 0, box.height > 0 else { return }
        var toUnit = CGAffineTransform(translationX: -box.minX, y: -box.minY)
            .concatenating(CGAffineTransform(scaleX: 1 / box.width, y: 1 / box.height))
        var result = shapes[0].shape
        result.kind = .custom
        result.frame = Rect(x: box.minX, y: box.minY, width: box.width, height: box.height)
        result.path = path.copy(using: &toUnit)?.elements
        let replaced = Set(shapes.map(\.id))
        let item = Item(content: .shape(result))
        change { board in
            let at = board.items.firstIndex { replaced.contains($0.id) } ?? board.items.count
            board.items.removeAll { replaced.contains($0.id) }
            board.items.insert(item, at: min(at, board.items.count))
        }
        selection = [item.id]
    }
}
