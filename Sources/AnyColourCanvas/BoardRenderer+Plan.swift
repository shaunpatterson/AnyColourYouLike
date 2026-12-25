import AnyColourCore
import CoreGraphics
import Foundation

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
        var (plan, runs) = outline(scene, over: area, covering: tiles.coverage(of: area), on: tiles.grid)
        plan.fill(with: runs, from: tiles, in: area)
        return plan
    }

    /// The steps that show `area`, the ones for ink still without pictures, and the ink each of those shows.
    func outline(
        _ scene: Scene, over area: PixelRect, covering: PixelRect, on grid: PixelGrid
    ) -> (plan: Plan, runs: [[InkRun]]) {
        let board = scene.board
        let darkened = dark && board.background == .white
        var plan = Plan(board: board, canvas: darkened ? Self.darkBackground : board.background, grid: grid)
        let visible = grid.board(area).insetBy(-shadowReach)
        let covered = grid.board(covering)
        let grounds = board.grounds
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
                    let shown = board.captioned(stored, on: grounds)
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
        context.setFillColor(plan.canvas.cgColor)
        context.fill(area.cgRect)
        if plan.board.showsGrid {
            context.saveGState()
            leaveOutPages(plan, over: area, in: context)
            drawPaper(plan.board, area, on: plan.canvas, in: context)
            context.restoreGState()
        }
        var renderer = self
        renderer.canvas = plan.canvas
        for step in plan.steps { renderer.draw(step, plan.grid, in: context) }
    }

    /// A page has paper of its own, over which the pattern of the board would only be in the way.
    private func leaveOutPages(_ plan: Plan, over area: Rect, in context: CGContext) {
        for case .item(let item) in plan.steps where item.isPage {
            var turn = CGAffineTransform(translationX: item.frame.midX, y: item.frame.midY)
                .rotated(by: item.rotation).translatedBy(x: -item.frame.midX, y: -item.frame.midY)
            context.addRect(area.cgRect)
            context.addPath(CGPath(rect: item.frame.cgRect, transform: &turn))
            context.clip(using: .evenOdd)
        }
    }

    func draw(_ step: Plan.Step, _ grid: PixelGrid, in context: CGContext) {
        switch step {
        case .ink(let pieces): draw(pieces, grid, in: context)
        case .item(let item): drawWhole(item, in: context) { draw(item, in: context) }
        case .marked(let item, let pieces): drawWhole(item, in: context) { draw(pieces, grid, in: context) }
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
        for piece in pieces { drawUpright(piece.image, in: grid.board(piece.place).cgRect, context: context) }
    }
}

private extension BoardRenderer.Plan {
    /// Gives each step that draws ink the pictures of its run.
    @MainActor
    mutating func fill(with runs: [[InkRun]], from tiles: InkTiles, in area: PixelRect) {
        var pieces = tiles.pieces(of: runs.flatMap(\.self), in: area)[...]
        var left = runs[...]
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

extension Item {
    /// Frames are see-through but for a tint, and pages of paper have none.
    var isPage: Bool {
        if isContainer, case .shape(let shape) = content { shape.fill == nil } else { false }
    }
}

private extension Item {
    var isPlainInk: Bool {
        guard case .ink = content else { return false }
        return meta.isPlain
    }
}
