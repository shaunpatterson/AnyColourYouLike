import AnyColourCore
import CoreGraphics
import Foundation

/// A bitmap that shows a window on an endless plane of pixels. What leaves the window on one side makes room for what
/// enters on the other, so scrolling moves nothing.
@MainActor
final class CanvasStore {
    /// Pixels are filled in whole squares of this size.
    static let side = 256
    private static let margin = 1

    /// In squares.
    let columns, rows: Int
    let space: CGColorSpace
    private let context: CGContext
    /// Pictures of the squares shown lately. A square that has not changed keeps its picture, and with it whatever
    /// copy the system has made for the screen.
    private var pictures: [CGImage?]
    /// All of it, while it is being stretched and does not change.
    private var whole: CGImage?
    private var bounds: PixelRect { PixelRect(minX: 0, minY: 0, maxX: columns, maxY: rows).scaled(Self.side) }

    /// Room for a view of this size anywhere on the plane, and a square more on every side.
    init?(width: Int, height: Int, space: CGColorSpace) {
        func count(_ length: Int) -> Int { (length - 1).dividedDown(by: Self.side) + 2 + 2 * Self.margin }
        (columns, rows) = (count(width), count(height))
        guard
            let bitmap = CGContext.screenBitmap(
                width: columns * Self.side, height: rows * Self.side, space: space)
        else { return nil }
        (context, self.space) = (bitmap, space)
        pictures = Array(repeating: nil, count: columns * rows)
        // From here on y points down, as it does on the board.
        context.translateBy(x: 0, y: Double(rows * Self.side))
        context.scaleBy(x: 1, y: -1)
    }

    func fits(width: Int, height: Int, space: CGColorSpace) -> Bool {
        space == self.space && (width - 1).dividedDown(by: Self.side) + 2 + 2 * Self.margin == columns
            && (height - 1).dividedDown(by: Self.side) + 2 + 2 * Self.margin == rows
    }

    /// The most that can be held at once around `squares`.
    func window(around squares: PixelRect) -> PixelRect {
        PixelRect(
            minX: squares.minX - (columns - squares.width) / 2, minY: squares.minY - (rows - squares.height) / 2,
            maxX: squares.minX - (columns - squares.width) / 2 + columns,
            maxY: squares.minY - (rows - squares.height) / 2 + rows)
    }

    /// Calls `body` for each part of `area` that lies together in the bitmap, ready to draw at its place on the plane.
    func paint(_ area: PixelRect, _ grid: PixelGrid, _ body: (PixelRect, CGContext) -> Void) {
        whole = nil
        for square in area.squares(Self.side).cells { pictures[slot(of: square)] = nil }
        for (part, corner) in parts(of: area) {
            context.saveGState()
            context.translateBy(x: Double(part.minX - corner.minX), y: Double(part.minY - corner.minY))
            context.clip(to: CGRect(x: 0, y: 0, width: part.width, height: part.height))
            context.concatenate(grid.transform(from: part))
            body(part, context)
            context.restoreGState()
        }
    }

    /// Copies `area`, pixel for pixel, to a context whose y axis points down and which has `scale` pixels to a unit.
    func show(_ area: PixelRect, scale: Double, in context: CGContext) {
        context.saveGState()
        context.interpolationQuality = .none
        for square in area.squares(Self.side).cells {
            let place = square.scaled(Self.side)
            guard let picture = picture(of: square) else { continue }
            let corner = CGPoint(x: Double(place.minX - area.minX) / scale, y: Double(place.minY - area.minY) / scale)
            let length = Double(Self.side) / scale
            draw(picture, at: corner, size: CGSize(width: length, height: length), in: context)
        }
        context.restoreGState()
    }

    /// Fits `area` to `target`, in a context whose y axis points down.
    func stretch(_ area: PixelRect, to target: CGRect, in context: CGContext) {
        whole = whole ?? self.context.makeImage()
        guard let image = whole else { return }
        let across = target.width / Double(area.width), down = target.height / Double(area.height)
        for (part, corner) in parts(of: area) {
            let place = CGRect(
                x: target.minX + Double(part.minX - area.minX) * across,
                y: target.minY + Double(part.minY - area.minY) * down, width: Double(part.width) * across,
                height: Double(part.height) * down)
            context.saveGState()
            // Smoothing takes three times as long, and the sharp picture is only a moment away.
            context.interpolationQuality = .none
            context.clip(to: place)
            // Where the whole bitmap would be for this part to land in its place.
            draw(
                image,
                at: CGPoint(
                    x: place.minX - Double(part.minX - corner.minX) * across,
                    y: place.minY - Double(part.minY - corner.minY) * down),
                size: CGSize(width: Double(bounds.width) * across, height: Double(bounds.height) * down), in: context)
            context.restoreGState()
        }
    }

    private func draw(_ image: CGImage, at corner: CGPoint, size: CGSize, in context: CGContext) {
        context.saveGState()
        context.translateBy(x: corner.x, y: corner.y + size.height)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: size))
        context.restoreGState()
    }

    // MARK: Squares

    private func slot(of square: PixelRect) -> Int {
        let column = square.minX - square.minX.dividedDown(by: columns) * columns
        let row = square.minY - square.minY.dividedDown(by: rows) * rows
        return row * columns + column
    }

    private func picture(of square: PixelRect) -> CGImage? {
        let slot = slot(of: square)
        if let picture = pictures[slot] { return picture }
        let (row, column) = (slot / columns, slot % columns)
        let bytesPerPixel = context.bitsPerPixel / 8
        let bytesPerRow = Self.side * bytesPerPixel
        guard let bitmap = context.data else { return nil }
        // Copied by hand: a picture made by the context would have it copy everything before the next change.
        var bytes = Data(capacity: Self.side * bytesPerRow)
        for line in 0..<Self.side {
            let start = (row * Self.side + line) * context.bytesPerRow + column * bytesPerRow
            bytes.append((bitmap + start).assumingMemoryBound(to: UInt8.self), count: bytesPerRow)
        }
        let picture = CGDataProvider(data: bytes as CFData).flatMap { provider in
            CGImage(
                width: Self.side, height: Self.side, bitsPerComponent: context.bitsPerComponent,
                bitsPerPixel: context.bitsPerPixel, bytesPerRow: bytesPerRow, space: space,
                bitmapInfo: context.bitmapInfo, provider: provider, decode: nil, shouldInterpolate: false,
                intent: .defaultIntent)
        }
        pictures[slot] = picture
        return picture
    }

    /// The parts of `area` between the places where the plane wraps round the bitmap, each with the position on the
    /// plane of the bitmap's corner.
    private func parts(of area: PixelRect) -> [(part: PixelRect, corner: PixelRect)] {
        if area.isEmpty { return [] }
        let turns = PixelRect(
            minX: area.minX.dividedDown(by: bounds.width), minY: area.minY.dividedDown(by: bounds.height),
            maxX: (area.maxX - 1).dividedDown(by: bounds.width) + 1,
            maxY: (area.maxY - 1).dividedDown(by: bounds.height) + 1)
        return turns.cells.map { turn in
            let corner = PixelRect(
                minX: turn.minX * bounds.width, minY: turn.minY * bounds.height, maxX: turn.maxX * bounds.width,
                maxY: turn.maxY * bounds.height)
            return (area.intersection(corner), corner)
        }
    }
}
