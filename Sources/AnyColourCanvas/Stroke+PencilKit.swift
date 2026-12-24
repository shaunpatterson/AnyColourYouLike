import AnyColourCore
import PencilKit

#if canImport(UIKit)
    import UIKit
    public typealias PlatformColor = UIColor
    public typealias PlatformBezierPath = UIBezierPath
#else
    import AppKit
    public typealias PlatformColor = NSColor
    public typealias PlatformBezierPath = NSBezierPath
#endif

private let rgbaCount = 4

private let extendedSRGB: CGColorSpace = {
    guard let space = CGColorSpace(name: CGColorSpace.extendedSRGB) else {
        preconditionFailure("CoreGraphics always provides extended sRGB")
    }
    return space
}()

public extension Stroke {
    /// Captures a finished PencilKit stroke.
    init(_ stroke: PKStroke) {
        let converted = stroke.ink.color.cgColor.converted(to: extendedSRGB, intent: .defaultIntent, options: nil)
        guard let c = converted?.components, c.count == rgbaCount else {
            preconditionFailure("an ink colour is always convertible to RGBA")
        }
        let t = stroke.transform
        self.init(
            inkType: stroke.ink.inkType.rawValue,
            // swiftlint:disable:next no_magic_numbers
            color: RGBA(r: c[0], g: c[1], b: c[2], a: c[3]),
            createdAt: stroke.path.creationDate.timeIntervalSince1970,
            transform: Transform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty),
            mask: stroke.mask.map(Mask.init),
            randomSeed: stroke.randomSeed,
            points: stroke.path.map { p in
                StrokePoint(
                    x: p.location.x, y: p.location.y, timeOffset: p.timeOffset,
                    width: p.size.width, height: p.size.height, opacity: p.opacity, force: p.force,
                    azimuth: p.azimuth, altitude: p.altitude, secondaryScale: p.secondaryScale,
                    threshold: p.threshold)
            })
    }

    var pkStroke: PKStroke { pkStroke(with: pkInk) }

    internal var pkInk: PKInk {
        let components = [color.r, color.g, color.b, color.a].map { CGFloat($0) }
        guard let cg = CGColor(colorSpace: extendedSRGB, components: components) else {
            preconditionFailure("four components always make an extended sRGB colour")
        }
        #if canImport(UIKit)
            let platformColor = PlatformColor(cgColor: cg)
        #else
            let platformColor = PlatformColor(cgColor: cg) ?? .black
        #endif
        // An ink from a newer OS draws as a pen; the stored stroke keeps its real type.
        return PKInk(drawnType, color: platformColor)
    }

    private var drawnType: PKInk.InkType {
        let type = PKInk.InkType(rawValue: inkType) ?? .pen
        switch type {
        case .pencil, .marker, .crayon, .watercolor: return isWithinReach ? type : .monoline
        default: return type
        }
    }

    /// PencilKit lays inks with a grain down dab by dab, and keeps every dab in memory: a line from one end of the
    /// numbers to the other never gets done. One this many times as long as it is wide comes from a damaged file.
    private var isWithinReach: Bool {
        let mostDabs = 200_000.0
        let thinnest = points.reduce(.infinity) { min($0, $1.width, $1.height) }
        let length = zip(points, points.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        return length <= mostDabs * max(1, thinnest)
    }

    internal func pkStroke(with ink: PKInk) -> PKStroke {
        let path = PKStrokePath(
            controlPoints: points.map { p in
                PKStrokePoint(
                    location: CGPoint(x: p.x, y: p.y), timeOffset: p.timeOffset,
                    size: CGSize(width: p.width, height: p.height), opacity: p.opacity, force: p.force,
                    azimuth: p.azimuth, altitude: p.altitude, secondaryScale: p.secondaryScale,
                    threshold: p.threshold)
            },
            creationDate: Date(timeIntervalSince1970: createdAt))
        let t = transform
        return PKStroke(
            ink: ink, path: path,
            transform: CGAffineTransform(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty),
            mask: mask?.bezierPath, randomSeed: randomSeed)
    }
}

extension Stroke.Mask {
    init(_ path: PlatformBezierPath) {
        var elements: [PathElement] = []
        path.cgPath.applyWithBlock { pointer in
            let e = pointer.pointee
            let p = e.points
            switch e.type {
            case .moveToPoint: elements.append(.move(x: p[0].x, y: p[0].y))
            case .addLineToPoint: elements.append(.line(x: p[0].x, y: p[0].y))
            case .addQuadCurveToPoint:
                elements.append(.quad(cx: p[0].x, cy: p[0].y, x: p[1].x, y: p[1].y))
            case .addCurveToPoint:
                // swiftlint:disable:next no_magic_numbers
                elements.append(.cubic(c1x: p[0].x, c1y: p[0].y, c2x: p[1].x, c2y: p[1].y, x: p[2].x, y: p[2].y))
            case .closeSubpath: elements.append(.close)
            @unknown default: break
            }
        }
        #if canImport(UIKit)
            self.init(evenOdd: path.usesEvenOddFillRule, elements: elements)
        #else
            self.init(evenOdd: path.windingRule == .evenOdd, elements: elements)
        #endif
    }

    var bezierPath: PlatformBezierPath {
        let cg = CGMutablePath()
        for element in elements {
            switch element {
            case .move(let x, let y): cg.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y): cg.addLine(to: CGPoint(x: x, y: y))
            case .quad(let cx, let cy, let x, let y):
                cg.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
                cg.addCurve(
                    to: CGPoint(x: x, y: y), control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y))
            case .close: cg.closeSubpath()
            }
        }
        let path = PlatformBezierPath(cgPath: cg)
        #if canImport(UIKit)
            path.usesEvenOddFillRule = evenOdd
        #else
            path.windingRule = evenOdd ? .evenOdd : .nonZero
        #endif
        return path
    }
}
