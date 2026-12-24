import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension BoardRenderer {
    /// A board, where its items are, and what is being drawn on top of it but is not on it yet.
    struct Scene {
        var board: Board
        var index: BoardIndex
        var extras: [Item] = []
    }

    /// What to draw in one area, back to front, with its ink ready.
    struct Plan {
        enum Step {
            case ink([InkTiles.Piece])
            case item(Item)
            /// Ink with something of its own: a link, a comment or see-through strokes.
            case marked(Item, [InkTiles.Piece])

            var hasInk: Bool { if case .item = self { false } else { true } }
        }

        var board: Board
        var canvas: RGBA
        var grid: PixelGrid
        var steps: [Step] = []
    }

    /// How far shadows reach from what casts them, in points.
    private static let shadow = 20.0

    /// The furthest a shadow can reach, in board units.
    var shadowReach: Double { Self.shadow * abs(shadowUnit.width) / min(1, scale) }

    @MainActor
    func plan(_ scene: Scene, area: PixelRect, tiles: InkTiles) -> Plan {
        let outlined = outline(scene, area: area, tiles: tiles)
        var plan = outlined.plan
        plan.fill(with: outlined.runs[...], from: tiles, in: area)
        return plan
    }

    /// The plan with its ink still to be made, from one list of runs for each step that has any.
    @MainActor
    func outline(_ scene: Scene, area: PixelRect, tiles: InkTiles) -> (plan: Plan, runs: [[InkRun]]) {
        let board = scene.board
        let darkened = dark && board.background == .white
        var plan = Plan(
            board: board, canvas: darkened ? Self.darkBackground : board.background, grid: tiles.grid)
        let visible = tiles.grid.board(area).insetBy(-shadowReach)
        let covered = tiles.grid.board(tiles.coverage(of: area))
        var runs: [InkRun] = []
        // The last drawing added to the last run, while more may still join it.
        var last: Int?
        for i in scene.positions(near: visible.union(covered)) {
            let stored = scene.item(i)
            guard board.isVisible(stored) else { continue }
            let extent = scene.extent(i)
            guard case .ink = stored.content else {
                last = nil
                if extent.intersects(visible) {
                    let shown = board.captioned(stored)
                    plan.steps.append(.item(darkened ? Self.adapted(shown) : shown))
                }
                continue
            }
            let item = darkened ? Self.adapted(stored) : stored
            guard case .ink(let strokes) = item.content else { continue }
            let part = InkRun.Part(id: item.id, strokes: strokes, extent: extent)
            if let before = last, item.isPlainInk, !scene.isInterrupted(between: before, and: i) {
                runs[runs.count - 1].parts.append(part)
            } else {
                runs.append(InkRun(parts: [part]))
                plan.steps.append(item.isPlainInk ? .ink([]) : .marked(item, []))
            }
            last = item.isPlainInk ? i : nil
        }
        return (plan, runs.map(\.separated))
    }

    /// Draws the part of a plan that is in `area` of the board. The caller clips to it.
    func draw(_ plan: Plan, over area: Rect, in context: CGContext) {
        drawCanvas(plan, over: area, in: context)
        drawSteps(plan.steps, plan.grid, in: context)
    }

    func drawCanvas(_ plan: Plan, over area: Rect, in context: CGContext) {
        context.setFillColor(plan.canvas.cgColor)
        context.fill(area.cgRect)
        if plan.board.showsGrid { drawPaper(plan.board, area, on: plan.canvas, in: context) }
    }

    func drawSteps(_ steps: [Plan.Step], _ grid: PixelGrid, in context: CGContext) {
        for step in steps {
            switch step {
            case .ink(let pieces): draw(pieces, grid, in: context)
            case .item(let item): drawWhole(item, in: context) { draw(item, in: context) }
            case .marked(let item, let pieces): drawWhole(item, in: context) { draw(pieces, grid, in: context) }
            }
        }
    }

    /// Draws an item with its opacity and its markers.
    private func drawWhole(_ item: Item, in context: CGContext, _ body: () -> Void) {
        let opacity = item.meta.opacity ?? 1
        context.saveGState()
        if opacity < 1 {
            context.setAlpha(opacity)
            context.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        body()
        if opacity < 1 { context.endTransparencyLayer() }
        context.restoreGState()
        drawBadges(item, in: context)
    }

    private func draw(_ pieces: [InkTiles.Piece], _ grid: PixelGrid, in context: CGContext) {
        for piece in pieces {
            let image = outlines ? piece.image.packed ?? piece.image : piece.image
            drawUpright(image, in: grid.board(piece.place).cgRect, context: context)
        }
    }
}

extension BoardRenderer.Plan {
    /// Takes away the first steps, as many as have ink that fits on one sheet, with that ink made.
    @MainActor
    mutating func takeSteps(with runs: inout [[InkRun]], from tiles: InkTiles, in area: PixelRect) -> [Step] {
        let count = max(1, tiles.leading(runs, in: area))
        var inked = 0
        let end = steps.firstIndex { step in
            if step.hasInk { inked += 1 }
            return inked > count
        }
        var next = self
        next.steps = Array(steps[..<(end ?? steps.count)])
        next.fill(with: runs.prefix(count), from: tiles, in: area)
        steps.removeFirst(next.steps.count)
        runs.removeFirst(min(count, runs.count))
        return next.steps
    }

    /// Gives each step that draws ink the pictures of its run.
    @MainActor
    mutating func fill(with runs: ArraySlice<[InkRun]>, from tiles: InkTiles, in area: PixelRect) {
        var pieces = tiles.pieces(of: runs.flatMap(\.self), in: area)[...]
        var left = runs
        func next() -> [InkTiles.Piece] {
            let count = left.popFirst()?.count ?? 0
            defer { pieces = pieces.dropFirst(count) }
            return pieces.prefix(count).flatMap(\.self)
        }
        steps = steps.map { step in
            switch step {
            case .item: step
            case .ink: .ink(next())
            case .marked(let item, _): .marked(item, next())
            }
        }
    }
}

extension BoardRenderer.Scene {
    /// Puts an item in the place of the one with its identifier, or else on top.
    mutating func place(_ item: Item) {
        guard let i = index.position(of: item.id) else {
            extras.append(item)
            return
        }
        board.items[i] = item
        index.replace(at: i, with: item)
    }
}

private extension BoardRenderer.Scene {
    func item(_ i: Int) -> Item { i < board.items.count ? board.items[i] : extras[i - board.items.count] }

    func extent(_ i: Int) -> Rect {
        i < board.items.count ? index.extents[i] : extras[i - board.items.count].extent
    }

    func positions(near area: Rect) -> [Int] {
        index.positions(near: area) + extras.indices.map { board.items.count + $0 }
    }

    /// Whether something other than ink is on show between two drawings in the stack, wherever it is on the board.
    func isInterrupted(between a: Int, and b: Int) -> Bool {
        ((a + 1)..<b).contains { i in
            let item = item(i)
            return !item.isPlainInk && board.isVisible(item)
        }
    }
}

private extension Item {
    var isPlainInk: Bool {
        guard case .ink = content else { return false }
        return meta.isPlain
    }
}

private extension CGImage {
    /// The same picture kept compressed, which for ink takes a hundredth of the memory; `nil` when it is small anyway.
    var packed: CGImage? {
        let data = NSMutableData()
        guard width * height > 1 << 20,
            let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, self, nil)
        guard CGImageDestinationFinalize(destination), let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(
            pngDataProviderSource: provider, decode: nil, shouldInterpolate: shouldInterpolate, intent: .defaultIntent)
    }
}
