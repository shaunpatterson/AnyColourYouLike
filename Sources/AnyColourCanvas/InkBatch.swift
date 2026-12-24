import AnyColourCore
import CoreGraphics
import PencilKit

/// Ink drawn by PencilKit in one go. It can come from several runs, as long as no run's strokes reach into another's
/// picture: then each picture is the same as if it had been drawn alone.
@MainActor
struct InkBatch {
    struct Run {
        /// Each stroke with the pixels it may touch.
        var strokes: [(stroke: Stroke, box: PixelRect)] = []
        /// The pictures wanted.
        var places: [InkTiles.Key: PixelRect] = [:]

        var area: PixelRect { places.values.reduce(.empty) { $0.union($1) } }
    }

    /// Longest side of one picture, in pixels.
    static let largestSide = 8_192
    /// The same for exports. PencilKit needs several times the memory of the picture while it draws one.
    static let exportSide = 4_096

    private let side: Int
    private var runs: [Run] = []
    private var area = PixelRect.empty
    private var taken: Occupancy

    /// Shares the runs out over as few batches as will do.
    static func pack(_ runs: [Run], side: Int) -> [Self] {
        let filled = runs.filter { !$0.places.isEmpty }
        // One run cannot get in the way of itself.
        let whole = filled.count > 1 ? filled.reduce(PixelRect.empty) { $0.union($1.area) } : .empty
        var batches: [Self] = []
        for run in filled {
            if let fit = batches.indices.first(where: { batches[$0].hasRoom(for: run) }) {
                batches[fit].add(run)
            } else {
                var batch = Self(side: side, taken: Occupancy(whole))
                batch.add(run)
                batches.append(batch)
            }
        }
        return batches
    }

    /// How many of the first groups go on one sheet together.
    static func leading(_ groups: some Sequence<[Run]>, in area: PixelRect, side: Int) -> Int {
        var sheet = Self(side: side, taken: Occupancy(area))
        var count = 0
        for group in groups {
            for run in group where !run.places.isEmpty {
                guard sheet.hasRoom(for: run) else { return count }
                sheet.add(run)
            }
            count += 1
        }
        return count
    }

    private init(side: Int, taken: Occupancy) { (self.side, self.taken) = (side, taken) }

    private func hasRoom(for run: Run) -> Bool {
        let next = area.union(run.area)
        return max(next.width, next.height) <= side
            && run.places.values.allSatisfy(taken.isFree) && run.strokes.allSatisfy { taken.isFree($0.box) }
    }

    private mutating func add(_ run: Run) {
        runs.append(run)
        area = area.union(run.area)
        for place in run.places.values { taken.fill(place) }
        for stroke in run.strokes { taken.fill(stroke.box) }
    }

    /// Draws everything at once and hands out the pictures. A cut-out keeps the whole sheet in memory, so what is
    /// to be remembered is copied, in the colours of the canvas.
    func draw(on grid: PixelGrid, copyingTo space: CGColorSpace?, _ give: (InkTiles.Key, InkTiles.Piece) -> Void) {
        // PencilKit starts a picture on a whole pixel of its own, so the ink is moved for that to be this one's corner.
        let corner = Point(x: grid.offset.x + Double(area.minX), y: grid.offset.y + Double(area.minY))
        let strokes = runs.flatMap(\.strokes).map { stroke, _ in
            var moved = stroke
            moved.transform.tx -= corner.x / grid.scale
            moved.transform.ty -= corner.y / grid.scale
            return moved
        }
        // It rounds outwards too: an edge that rounding has put a hair past its pixel would add another.
        let hair = 0.005
        let frame = CGRect(
            x: hair / grid.scale, y: hair / grid.scale, width: (Double(area.width) - 2 * hair) / grid.scale,
            height: (Double(area.height) - 2 * hair) / grid.scale)
        guard let sheet = InkRenderer.image(InkRenderer.drawing(strokes), in: frame, scale: grid.scale) else { return }
        for run in runs {
            for (key, place) in run.places {
                let part = CGRect(
                    x: place.minX - area.minX, y: place.minY - area.minY, width: place.width, height: place.height)
                guard let cut = sheet.cropping(to: part), let image = space.map({ Self.copy(cut, $0) }) ?? cut
                else { continue }
                give(key, InkTiles.Piece(place: place, image: image))
            }
        }
    }

    private static func copy(_ image: CGImage, _ space: CGColorSpace) -> CGImage? {
        guard let context = CGContext.screenBitmap(width: image.width, height: image.height, space: space) else {
            return nil
        }
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
    }
}

extension CGContext {
    /// A bitmap in the layout screens use, which is the quickest to draw.
    static func screenBitmap(width: Int, height: Int, space: CGColorSpace) -> CGContext? {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }
}

/// Which parts of an area are in use: to the pixel, or to every few pixels of a large one.
private struct Occupancy {
    private static let fineArea = 1 << 20

    private let step: Int
    private let area: PixelRect
    private var rows: [[Bool]]

    init(_ area: PixelRect) {
        step = max(1, Int((Double(area.area) / Double(Self.fineArea)).squareRoot().rounded(.up)))
        self.area = area.squares(step)
        rows = Array(repeating: Array(repeating: false, count: self.area.width), count: self.area.height)
    }

    /// The marks for `box`, counted from the corner of the area.
    private func marks(_ box: PixelRect) -> (across: Range<Int>, down: Range<Int>) {
        let cut = box.squares(step).intersection(area)
        if cut.isEmpty { return (0..<0, 0..<0) }
        return (cut.minX - area.minX..<cut.maxX - area.minX, cut.minY - area.minY..<cut.maxY - area.minY)
    }

    func isFree(_ box: PixelRect) -> Bool {
        let (across, down) = marks(box)
        return down.allSatisfy { y in !rows[y][across].contains(true) }
    }

    mutating func fill(_ box: PixelRect) {
        let (across, down) = marks(box)
        for y in down {
            for x in across { rows[y][x] = true }
        }
    }
}
