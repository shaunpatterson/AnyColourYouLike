import AnyColourCore
import CoreGraphics
import Foundation

/// Draws a board a little at a time, away from the main thread but for the ink. However large the board, only one
/// sheet of ink is in memory at once.
struct PatientDrawing {
    let renderer: BoardRenderer
    let scene: BoardRenderer.Scene
    let grid: PixelGrid
    /// Compresses pictures of ink, for a context that holds on to what is drawn in it.
    var packsInk = false
    /// Waits for ink that cannot be drawn just now, and fails when that takes too long. Otherwise it is left out.
    var needsAllInk = false
    /// Told whenever a compressed picture is used.
    var onRead: @Sendable () -> Void = {
        // Most contexts use a picture as soon as it is drawn.
    }

    struct Outcome {
        /// How many compressed pictures the context now holds.
        var pictures = 0
        /// How many pictures of ink PencilKit could not make.
        var lost = 0
    }

    /// Draws the pixels in `area`.
    @discardableResult
    func draw(
        _ area: PixelRect, in context: CGContext, progress: (Double) -> Void
    ) async throws -> Outcome {
        let (plan, runs) = renderer.outline(scene, over: area, covering: area, on: grid)
        var renderer = renderer
        renderer.canvas = plan.canvas
        let jobs = runs.map { $0.flatMap { InkJob.jobs(for: $0, in: area, on: grid) } }
        var pictures = Pictures(jobs: Array(jobs.joined()), drawing: self)
        renderer.draw(
            BoardRenderer.Plan(board: plan.board, canvas: plan.canvas, grid: grid), over: grid.board(area), in: context)
        var left = jobs[...]
        var done = 0
        func advance() {
            done += 1
            progress(Double(done) / Double(plan.steps.count + pictures.jobs.count))
        }
        for step in plan.steps {
            try Task.checkCancellation()
            switch step {
            case .item: autoreleasepool { renderer.draw(step, grid, in: context) }
            case .ink:
                // One at a time: together, they might take up more memory than there is.
                for _ in left.popFirst() ?? [] {
                    let pieces = try await pictures.next()
                    renderer.draw(.ink(pieces), grid, in: context)
                    advance()
                }
            case .marked(let item, _):
                var pieces: [InkTiles.Piece] = []
                for _ in left.popFirst() ?? [] {
                    pieces += try await pictures.next()
                    advance()
                }
                renderer.draw(.marked(item, pieces), grid, in: context)
            }
            advance()
        }
        return pictures.outcome
    }

    /// The pictures of ink in the order they are needed, made a sheet at a time.
    private struct Pictures {
        let jobs: [InkJob]
        let drawing: PatientDrawing
        private(set) var outcome = Outcome()
        private var sheets: ArraySlice<InkSheet>
        private var ready: ArraySlice<InkTiles.Piece?> = []

        init(jobs: [InkJob], drawing: PatientDrawing) {
            (self.jobs, self.drawing) = (jobs, drawing)
            sheets = InkSheet.pack(jobs)[...]
        }

        /// The next picture; none if nothing is on it.
        mutating func next() async throws -> [InkTiles.Piece] {
            if ready.isEmpty, let sheet = sheets.popFirst() {
                try Task.checkCancellation()
                ready = []
                let image =
                    if drawing.needsAllInk {
                        try await sheet.drawWhole(jobs, on: drawing.grid)
                    } else {
                        await sheet.draw(jobs, on: drawing.grid)
                    }
                if image == nil { outcome.lost += sheet.spots.count }
                ready = autoreleasepool { cut(sheet, image) }[...]
            }
            guard let made = ready.popFirst(), let piece = made else { return [] }
            outcome.pictures += 1
            return [piece]
        }

        private func cut(_ sheet: InkSheet, _ image: CGImage?) -> [InkTiles.Piece?] {
            let pixels = drawing.packsInk ? image.flatMap(PackedPixels.Sheet.init) : nil
            return sheet.spots.map { spot in
                let place = jobs[spot.job].place
                let part = place.moved(right: spot.x - place.minX, down: spot.y - place.minY)
                let cut =
                    if let pixels {
                        PackedPixels.image(of: part, in: pixels, onRead: drawing.onRead)
                    } else {
                        image?.cropping(
                            to: CGRect(x: part.minX, y: part.minY, width: part.width, height: part.height))
                    }
                return cut.map { InkTiles.Piece(place: place, image: $0) }
            }
        }
    }
}
