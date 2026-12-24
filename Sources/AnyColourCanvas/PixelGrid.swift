import AnyColourCore
import CoreGraphics

/// Whole pixels, counted across the entire board at one zoom, y down.
struct PixelRect: Hashable {
    static let empty = Self(minX: 0, minY: 0, maxX: 0, maxY: 0)

    var minX, minY, maxX, maxY: Int

    var width: Int { maxX - minX }
    var height: Int { maxY - minY }
    var isEmpty: Bool { width <= 0 || height <= 0 }
    var area: Int { isEmpty ? 0 : width * height }

    func intersection(_ o: Self) -> Self {
        let cut = Self(
            minX: max(minX, o.minX), minY: max(minY, o.minY), maxX: min(maxX, o.maxX), maxY: min(maxY, o.maxY))
        return cut.isEmpty ? .empty : cut
    }

    func intersects(_ o: Self) -> Bool {
        max(minX, o.minX) < min(maxX, o.maxX) && max(minY, o.minY) < min(maxY, o.maxY)
    }

    func union(_ o: Self) -> Self {
        if isEmpty { return o }
        if o.isEmpty { return self }
        return Self(
            minX: min(minX, o.minX), minY: min(minY, o.minY), maxX: max(maxX, o.maxX), maxY: max(maxY, o.maxY))
    }

    func contains(_ o: Self) -> Bool { intersection(o) == o }

    /// What is left of this after taking away `o`, as up to four rectangles.
    func subtracting(_ o: Self) -> [Self] {
        let cut = intersection(o)
        if cut.isEmpty { return isEmpty ? [] : [self] }
        return [
            Self(minX: minX, minY: minY, maxX: maxX, maxY: cut.minY),
            Self(minX: minX, minY: cut.maxY, maxX: maxX, maxY: maxY),
            Self(minX: minX, minY: cut.minY, maxX: cut.minX, maxY: cut.maxY),
            Self(minX: cut.maxX, minY: cut.minY, maxX: maxX, maxY: cut.maxY),
        ]
        .filter { !$0.isEmpty }
    }

    /// The squares of `side` pixels this touches, numbered from the board's origin.
    func squares(_ side: Int) -> Self {
        if isEmpty { return .empty }
        return Self(
            minX: minX.dividedDown(by: side), minY: minY.dividedDown(by: side),
            maxX: (maxX - 1).dividedDown(by: side) + 1, maxY: (maxY - 1).dividedDown(by: side) + 1)
    }

    func moved(right x: Int, down y: Int) -> Self {
        Self(minX: minX + x, minY: minY + y, maxX: maxX + x, maxY: maxY + y)
    }

    func scaled(_ factor: Int) -> Self {
        Self(minX: minX * factor, minY: minY * factor, maxX: maxX * factor, maxY: maxY * factor)
    }

    /// Every whole position inside, row by row.
    var cells: [Self] {
        (minY..<max(minY, maxY)).flatMap { y in
            (minX..<max(minX, maxX)).map { x in Self(minX: x, minY: y, maxX: x + 1, maxY: y + 1) }
        }
    }
}

extension Int {
    /// Division rounding down, also below zero.
    func dividedDown(by divisor: Int) -> Int {
        let (quotient, remainder) = quotientAndRemainder(dividingBy: divisor)
        return remainder < 0 ? quotient - 1 : quotient
    }

    /// Board files can hold any number, and `Int(_:)` crashes on what does not fit.
    init(bounded value: Double) {
        let limit = 1e15
        self = value.isNaN ? 0 : Self(Swift.max(-limit, Swift.min(limit, value)))
    }
}

/// Where the board's coordinates fall on the pixels of one zoom.
struct PixelGrid: Equatable {
    /// Pixels per board unit.
    var scale: Double
    /// In pixels: taken off every coordinate, so that a view need not start on a multiple of a pixel.
    var offset: Point

    init(scale: Double, offset: Point) {
        (self.scale, self.offset) = (scale, offset)
    }

    /// The grid on which a view whose corner is at `start`, in pixels, begins with a whole pixel.
    init(scale: Double, startingAt start: Point) {
        let part = Point(x: start.x - start.x.rounded(.down), y: start.y - start.y.rounded(.down))
        self.init(scale: scale, offset: part.x.isFinite && part.y.isFinite ? part : .zero)
    }

    func board(_ r: PixelRect) -> Rect {
        Rect(
            x: (Double(r.minX) + offset.x) / scale, y: (Double(r.minY) + offset.y) / scale,
            width: Double(r.width) / scale, height: Double(r.height) / scale)
    }

    /// The pixels `rect` touches.
    func pixels(touching rect: Rect) -> PixelRect {
        PixelRect(
            minX: Int(bounded: (rect.minX * scale - offset.x).rounded(.down)),
            minY: Int(bounded: (rect.minY * scale - offset.y).rounded(.down)),
            maxX: Int(bounded: (rect.maxX * scale - offset.x).rounded(.up)),
            maxY: Int(bounded: (rect.maxY * scale - offset.y).rounded(.up)))
    }

    /// Maps the board to pixels, with `corner` at the origin.
    func transform(from corner: PixelRect) -> CGAffineTransform {
        CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale, tx: -offset.x - Double(corner.minX), ty: -offset.y - Double(corner.minY))
    }
}
