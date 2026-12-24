import Foundation

/// The inks offered where the system has no pen picker of its own: the same ones as the iPad's.
public enum PenKind: String, CaseIterable, Sendable {
    case pen = "com.apple.ink.pen"
    case monoline = "com.apple.ink.monoline"
    case pencil = "com.apple.ink.pencil"
    case marker = "com.apple.ink.marker"
    case fountainPen = "com.apple.ink.fountainpen"
    case crayon = "com.apple.ink.crayon"
    case watercolor = "com.apple.ink.watercolor"

    /// Thinner than the lower end PencilKit draws the smooth inks faintly or not at all.
    public var widths: ClosedRange<Double> {
        switch self {
        case .pen, .monoline, .fountainPen: 2.5...40
        case .pencil: 1...20
        case .marker, .crayon, .watercolor: 4...60
        }
    }

    var standard: Pen {
        switch self {
        case .pen, .monoline: Pen(color: .black, width: 4)
        case .pencil: Pen(color: .black, width: 3)
        case .marker: Pen(color: .yellow, width: 20, opacity: 0.8)
        case .fountainPen: Pen(color: .black, width: 6)
        case .crayon, .watercolor: Pen(color: .black, width: 16)
        }
    }

    /// How the flat nib is held, in radians: upright to highlight a line, slanted to write with.
    var nibAngle: Double {
        switch self {
        case .marker: .pi / 2
        case .fountainPen: 3 * .pi / 4
        case .pen, .monoline, .pencil, .crayon, .watercolor: 0
        }
    }

    /// Grainy inks build up where their dabs overlap, so each dab has to be fainter as well.
    var buildsUp: Bool { self == .pencil || self == .crayon }
}

/// How one ink is set.
public struct Pen: Codable, Equatable, Sendable {
    public var color: RGBA
    public var width: Double
    public var opacity: Double

    public init(color: RGBA, width: Double, opacity: Double = 1) {
        (self.color, self.width, self.opacity) = (color, width, opacity)
    }
}

/// The pen in hand and how each of the others was last set.
public struct PenSet: Codable, Equatable, Sendable {
    public var inkType = PenKind.pen.rawValue
    private var changed: [String: Pen] = [:]
    /// `nil` as long as it is as it was at first.
    var eraser: Eraser?

    public init() {
        // Every pen starts with its standard look.
    }

    /// `nil` for an ink that is not on offer here.
    public var kind: PenKind? { PenKind(rawValue: inkType) }

    /// The pen in hand.
    public var current: Pen {
        get { changed[inkType] ?? (kind ?? .pen).standard }
        set { changed[inkType] = newValue }
    }

    /// An empty stroke of the pen in hand.
    func stroke(began: Double) -> Stroke {
        let pen = current
        var color = pen.color
        // Settings come from a file, where two numbers may be too much for each other.
        color.a = min(1, max(0, color.a * pen.opacity))
        return Stroke(
            inkType: inkType, color: color, createdAt: began, randomSeed: UInt32.random(in: .min ... .max), points: [])
    }

    func point(_ p: Point, at offset: Double) -> StrokePoint {
        let pen = current
        return StrokePoint(
            x: p.x, y: p.y, timeOffset: offset, width: pen.width, height: pen.width,
            opacity: kind?.buildsUp == true ? pen.opacity : 1, force: 1, azimuth: kind?.nibAngle ?? 0,
            altitude: .pi / 2, secondaryScale: 1, threshold: 0)
    }
}

public extension CanvasController {
    var inkType: String {
        get { pens.inkType }
        set { pens.inkType = newValue }
    }
    var inkColor: RGBA {
        get { pens.current.color }
        set { pens.current.color = newValue }
    }
    var inkWidth: Double {
        get { pens.current.width }
        set { pens.current.width = newValue }
    }
    /// 0...1, on top of any transparency of the colour itself.
    var inkOpacity: Double {
        get { pens.current.opacity }
        set { pens.current.opacity = newValue }
    }
}
