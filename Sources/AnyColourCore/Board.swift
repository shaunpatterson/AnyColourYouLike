import Foundation

/// A board. `items` is ordered back to front: array order is z-order.
public struct Board: Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var items: [Item]

    public init(id: UUID = UUID(), title: String, items: [Item] = []) {
        self.id = id
        self.title = title
        self.items = items
    }
}

public struct Item: Equatable, Sendable, Identifiable {
    public enum Content: Equatable, Sendable {
        case ink([Stroke])
        case shape(Shape)
        case sticky(Sticky)
    }

    public var id: UUID
    public var content: Content

    public init(id: UUID = UUID(), content: Content) {
        self.id = id
        self.content = content
    }
}

/// Extended-range sRGB, so wide-gamut colours survive (components may fall outside 0...1).
public struct RGBA: Codable, Equatable, Sendable {
    public var r, g, b, a: Double

    public init(r: Double, g: Double, b: Double, a: Double = 1) {
        (self.r, self.g, self.b, self.a) = (r, g, b, a)
    }
}

public struct Rect: Codable, Equatable, Sendable {
    public var x, y, width, height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        (self.x, self.y, self.width, self.height) = (x, y, width, height)
    }
}

public struct Shape: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case rectangle, ellipse }

    public var kind: Kind
    public var frame: Rect
    public var color: RGBA

    public init(kind: Kind, frame: Rect, color: RGBA) {
        (self.kind, self.frame, self.color) = (kind, frame, color)
    }
}

public struct Sticky: Codable, Equatable, Sendable {
    public var frame: Rect
    public var text: String
    public var color: RGBA

    public init(frame: Rect, text: String, color: RGBA) {
        (self.frame, self.text, self.color) = (frame, text, color)
    }
}

/// One pen stroke: everything needed to redraw it identically.
public struct Stroke: Codable, Equatable, Sendable {
    public struct Transform: Codable, Equatable, Sendable {
        public var a, b, c, d, tx, ty: Double

        public init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) {
            (self.a, self.b, self.c, self.d, self.tx, self.ty) = (a, b, c, d, tx, ty)
        }

        public static let identity = Self(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)
    }

    /// The region left visible after partial erasing.
    public struct Mask: Codable, Equatable, Sendable {
        public enum Element: Codable, Equatable, Sendable {
            case move(x: Double, y: Double)
            case line(x: Double, y: Double)
            case quad(cx: Double, cy: Double, x: Double, y: Double)
            // A cubic Bézier is three points.
            // swiftlint:disable:next enum_case_associated_values_count
            case cubic(c1x: Double, c1y: Double, c2x: Double, c2y: Double, x: Double, y: Double)
            case close
        }

        public var evenOdd: Bool
        public var elements: [Element]

        public init(evenOdd: Bool, elements: [Element]) {
            (self.evenOdd, self.elements) = (evenOdd, elements)
        }
    }

    public var inkType: String
    public var color: RGBA
    /// Seconds since 1970.
    public var createdAt: Double
    public var transform: Transform
    public var mask: Mask?
    /// Drives the texture of grainy inks.
    public var randomSeed: UInt32
    public var points: [StrokePoint]

    public init(
        inkType: String, color: RGBA, createdAt: Double, transform: Transform = .identity,
        mask: Mask? = nil, randomSeed: UInt32, points: [StrokePoint]
    ) {
        (self.inkType, self.color, self.createdAt, self.transform) = (inkType, color, createdAt, transform)
        (self.mask, self.randomSeed, self.points) = (mask, randomSeed, points)
    }
}

/// A spline control point. Encoded as a fixed-order number array to keep boards small:
/// `[x, y, timeOffset, width, height, opacity, force, azimuth, altitude, secondaryScale, threshold]`.
public struct StrokePoint: Codable, Equatable, Sendable {
    public var x, y, timeOffset, width, height, opacity, force, azimuth, altitude, secondaryScale, threshold: Double

    public init(
        x: Double, y: Double, timeOffset: Double, width: Double, height: Double, opacity: Double,
        force: Double, azimuth: Double, altitude: Double, secondaryScale: Double, threshold: Double
    ) {
        (self.x, self.y, self.timeOffset, self.width, self.height) = (x, y, timeOffset, width, height)
        (self.opacity, self.force, self.azimuth, self.altitude) = (opacity, force, azimuth, altitude)
        (self.secondaryScale, self.threshold) = (secondaryScale, threshold)
    }

    public init(from decoder: any Decoder) throws {
        var c = try decoder.unkeyedContainer()
        func next() throws -> Double { try c.decode(Double.self) }
        try self.init(
            x: next(), y: next(), timeOffset: next(), width: next(), height: next(), opacity: next(),
            force: next(), azimuth: next(), altitude: next(), secondaryScale: next(), threshold: next())
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.unkeyedContainer()
        for v in [x, y, timeOffset, width, height, opacity, force, azimuth, altitude, secondaryScale, threshold] {
            try c.encode(v)
        }
    }
}
