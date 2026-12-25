import AnyColourCore
import CoreGraphics

/// One picture of ink to make for an export.
struct InkJob: Sendable {
    /// Longest side of a picture, in pixels. Larger ones would be fewer, but each has to fit in memory whole.
    static let side = 4_096

    var strokes: [Stroke] = []
    var place = PixelRect.empty
    /// The strokes reach outside the picture, so nothing else can be on the same sheet.
    var spills = false

    /// Pictures that together show the part of a run that is in `area`: one of all of it, or squares if it is large.
    static func jobs(for run: InkRun, in area: PixelRect, on grid: PixelGrid) -> [Self] {
        let boxed = run.parts.flatMap(\.strokes).map { ($0, grid.pixels(touching: $0.inkBounds)) }
        let whole = boxed.reduce(PixelRect.empty) { $0.union($1.1) }
        guard whole.intersects(area) else { return [] }
        if max(whole.width, whole.height) <= InkSheet.side { return [Self(strokes: boxed.map(\.0), place: whole)] }
        var squares: [PixelRect: Self] = [:]
        for (stroke, box) in boxed {
            let shown = box.intersection(area)
            for square in shown.squares(side).cells {
                squares[square, default: Self(spills: true)].add(stroke, over: square.scaled(side).intersection(shown))
            }
        }
        return squares.values.sorted { ($0.place.minY, $0.place.minX) < ($1.place.minY, $1.place.minX) }
    }

    private mutating func add(_ stroke: Stroke, over part: PixelRect) {
        strokes.append(stroke)
        place = place.union(part)
    }
}

/// Ink from all over a board, brought together to be drawn in one go: PencilKit takes about as long to draw one
/// stroke as a whole sheet.
struct InkSheet: Sendable {
    /// Longest side of a sheet that holds several pictures, in pixels.
    static let side = 2_048
    /// Drawing holds up the main thread, so not too much at a time.
    private static let strokeLimit = 4_000
    /// Between pictures, so that none smooths into the next.
    private static let gap = 2

    /// Which job is where on the sheet.
    struct Spot {
        var job: Int
        var x, y: Int
    }

    private(set) var spots: [Spot] = []
    private var size = PixelRect.empty
    private var row = PixelRect.empty
    private var strokes = 0

    /// Shares out the jobs in the order they are needed, so that only one sheet has to exist at a time.
    static func pack(_ jobs: [InkJob]) -> [Self] {
        var sheets: [Self] = []
        var isOpen = false
        for (index, job) in jobs.enumerated() {
            if job.spills {
                sheets.append(Self(job, index))
                isOpen = false
            } else if !isOpen || !sheets[sheets.count - 1].add(job, index) {
                sheets.append(Self(job, index))
                isOpen = true
            }
        }
        return sheets
    }

    private init(_ job: InkJob, _ index: Int) { put(job, index, x: 0, y: 0) }

    private mutating func add(_ job: InkJob, _ index: Int) -> Bool {
        guard strokes + job.strokes.count <= Self.strokeLimit else { return false }
        // Beside the last one, or else on a row below.
        var (x, y) = (row.maxX + Self.gap, row.minY)
        if x + job.place.width > Self.side { (x, y) = (0, size.maxY + Self.gap) }
        guard y + job.place.height <= Self.side else { return false }
        put(job, index, x: x, y: y)
        return true
    }

    private mutating func put(_ job: InkJob, _ index: Int, x: Int, y: Int) {
        spots.append(Spot(job: index, x: x, y: y))
        let box = PixelRect(minX: x, minY: y, maxX: x + job.place.width, maxY: y + job.place.height)
        size = size.union(box)
        row = y == row.minY ? row.union(box) : box
        strokes += job.strokes.count
    }

    /// The sheet with all of its ink, however long that takes; `nil` if PencilKit cannot draw it.
    @MainActor
    func drawWhole(_ jobs: [InkJob], on grid: PixelGrid) async throws -> CGImage? {
        var image: CGImage?
        try await SpareThread.current.insist {
            image = draw(jobs, on: grid)
            return image != nil || !SpareThread.current.isMissing
        }
        return image
    }

    @MainActor
    func draw(_ jobs: [InkJob], on grid: PixelGrid) -> CGImage? {
        let moved = spots.flatMap { spot -> [Stroke] in
            let job = jobs[spot.job]
            let x = (grid.offset.x + Double(job.place.minX - spot.x)) / grid.scale
            let y = (grid.offset.y + Double(job.place.minY - spot.y)) / grid.scale
            return job.strokes.map { stroke in
                var stroke = stroke
                (stroke.transform.tx, stroke.transform.ty) = (stroke.transform.tx - x, stroke.transform.ty - y)
                return stroke
            }
        }
        return InkRenderer.sheet(moved, width: size.maxX, height: size.maxY, scale: grid.scale)
    }
}

extension InkRenderer {
    /// Ink whose corner is at the origin, in a picture of exactly this many pixels.
    @MainActor
    static func sheet(_ strokes: [Stroke], width: Int, height: Int, scale: Double) -> CGImage? {
        // PencilKit rounds outwards: an edge that rounding has put a hair past its pixel would add another.
        let hair = 0.005
        let frame = CGRect(
            x: hair / scale, y: hair / scale, width: (Double(width) - 2 * hair) / scale,
            height: (Double(height) - 2 * hair) / scale)
        return image(drawing(strokes), in: frame, scale: scale)
    }
}
