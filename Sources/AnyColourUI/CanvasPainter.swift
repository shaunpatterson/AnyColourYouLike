import AnyColourCanvas
import AnyColourCore
import CoreGraphics

/// Draws the board plus selection, guides and whatever is being dragged.
@MainActor
package final class CanvasPainter {
    private static let handleSize = 10.0

    /// How long the zoom must rest before everything is drawn sharp.
    private static let rest = Duration.milliseconds(120)

    /// Set while the zoom keeps changing, when the canvas may be drawn stretched rather than sharp.
    package var isZooming = false
    private let cache = CanvasCache()
    private var resting: Task<Void, Never>?

    package init() {}

    /// Notes a step of a pinch. `redraw` is called once they have stopped coming.
    func pinched(redraw: @escaping () -> Void) {
        isZooming = true
        resting?.cancel()
        resting = Task {
            guard (try? await Task.sleep(for: Self.rest)) != nil else { return }
            isZooming = false
            redraw()
        }
    }

    package func paint(
        _ controller: CanvasController, images: Artwork, size: CGSize, pixelScale: Double,
        dark: Bool, in context: CGContext
    ) {
        var frame = CanvasCache.Frame(
            editor: controller.editor, viewport: controller.viewport, size: size, pixelScale: pixelScale)
        (frame.images, frame.dark, frame.isZooming) = (images, dark, isZooming)
        (frame.editing, frame.editingCell) = (controller.editingItem, controller.editingCell)
        frame.extras = controller.neatenedItems + controller.openedCovers + Self.beingDrawn(controller)
        let viewport = cache.draw(frame, in: context)
        context.saveGState()
        Self.enterBoard(viewport, in: context)
        let visible = Rect(viewport.origin, viewport.toBoard(Point(x: size.width, y: size.height)))
        Self.paintFrames(controller, dark: dark, in: context)
        Self.paintMarks(controller, visible: visible, in: context)
        Self.paintGeometry(controller, dark: dark, in: context)
        Self.paintScaling(controller, in: context)
        context.restoreGState()
    }

    /// A second screen, and the part of the board it shows, as large as fits.
    struct Audience {
        let area: AudienceArea
        /// In points.
        let size: CGSize
        let pixelScale: Double
        let dark: Bool
    }

    /// Draws what an audience sees: the board and what is being drawn, but none of the marks that help with editing.
    func paint(_ controller: CanvasController, images: Artwork, for audience: Audience, in context: CGContext) {
        let (area, size) = (audience.area.rect, audience.size)
        guard area.width > 0, area.height > 0 else { return }
        let zoom = min(size.width / area.width, size.height / area.height)
        let middle = area.center
        var frame = CanvasCache.Frame(
            editor: controller.editor,
            viewport: Viewport(
                origin: Point(x: middle.x - size.width / 2 / zoom, y: middle.y - size.height / 2 / zoom), zoom: zoom),
            size: size, pixelScale: audience.pixelScale)
        (frame.images, frame.dark, frame.extras) = (
            images, audience.dark, controller.openedCovers + Self.beingDrawn(controller)
        )
        context.saveGState()
        if audience.area.isCut {
            let (width, height) = (area.width * zoom, area.height * zoom)
            context.clip(
                to: CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height))
        }
        let viewport = cache.draw(frame, in: context)
        Self.enterBoard(viewport, in: context)
        BoardRenderer(dark: audience.dark).drawTitles(
            of: controller.frames, on: controller.editor.board.background, unit: 1 / zoom, in: context)
        Self.paintLaser(controller.laserTrail, zoom: zoom, in: context)
        context.restoreGState()
    }

    /// Switches from view points to board coordinates.
    static func enterBoard(_ viewport: Viewport, in context: CGContext) {
        context.scaleBy(x: viewport.zoom, y: viewport.zoom)
        context.translateBy(x: -viewport.origin.x, y: -viewport.origin.y)
    }

    /// The board with whatever is being drawn on top.
    static func boardBeingDrawn(_ controller: CanvasController) -> Board {
        var board = controller.shownBoard
        for open in controller.openedCovers {
            if let i = controller.editor.index.position(of: open.id) { board.items[i] = open }
        }
        board.items += beingDrawn(controller)
        return board
    }

    /// What is being drawn but is not on the board yet. Each has the same identifier in every frame.
    private static func beingDrawn(_ controller: CanvasController) -> [Item] {
        let editor = controller.editor
        var items: [Item] = []
        if let stroke = controller.liveStroke {
            let meta = ItemMeta(layer: editor.activeLayer)
            items.append(Item(id: editor.board.id, content: .ink([stroke]), meta: meta))
        }
        if let connector = controller.connectorPreview {
            items.append(Item(id: editor.board.id, content: .connector(connector)))
        }
        items += controller.linkPreview
        return items
    }

    /// The selection, guides and trails.
    static func paintMarks(_ controller: CanvasController, visible: Rect, in context: CGContext) {
        let accent = RGBA.blue.cgColor
        let hairline = 1 / controller.viewport.zoom
        context.setLineWidth(hairline)
        context.setStrokeColor(accent)
        paintSelection(controller, visible, in: context)
        paintCells(controller, in: context)
        if let marquee = controller.marquee {
            context.setFillColor(accent.copy(alpha: 0.12) ?? accent)
            context.fill(marquee.cgRect)
            context.stroke(marquee.cgRect)
        }
        context.setStrokeColor(RGBA.orange.cgColor)
        if let x = controller.guides.x {
            context.strokeLineSegments(between: [CGPoint(x: x, y: visible.minY), CGPoint(x: x, y: visible.maxY)])
        }
        if let y = controller.guides.y {
            context.strokeLineSegments(between: [CGPoint(x: visible.minX, y: y), CGPoint(x: visible.maxX, y: y)])
        }
        paintPassages(controller, in: context)
        paintRoom(controller, visible, in: context)
        paintTrails(controller, in: context)
    }

    /// Outlines and drag handles, sized in view points whatever the zoom.
    private static func paintSelection(
        _ controller: CanvasController, _ visible: Rect, in context: CGContext
    ) {
        let editor = controller.editor
        let side = handleSize / controller.viewport.zoom
        func knob(_ p: Point, round: Bool) {
            let rect = CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            if round {
                context.fillEllipse(in: rect)
                context.strokeEllipse(in: rect)
            } else {
                context.fill(rect)
                context.stroke(rect)
            }
        }
        if let (_, line) = controller.singleLine {
            knob(line.start.point, round: true)
            knob(line.end.point, round: true)
            return
        }
        if controller.selectionRotation == 0 {
            for box in editor.selectedBounds where box.intersects(visible) { context.stroke(box.cgRect) }
        }
        paintLinkHandles(controller, in: context)
        let corners = [Handle.topLeft, .topRight, .bottomRight, .bottomLeft]
            .compactMap { controller.position(of: $0) }
            .map { CGPoint(x: $0.x, y: $0.y) }
        guard let frame = editor.selectionFrame, !corners.isEmpty else { return }
        context.addLines(between: corners)
        context.closePath()
        context.strokePath()
        for handle in Handle.allCases {
            if let p = controller.position(of: handle) { knob(p, round: false) }
        }
        if let handle = controller.rotationHandle {
            let p = controller.viewport.toBoard(handle)
            context.strokeLineSegments(between: [CGPoint(x: frame.midX, y: frame.minY), CGPoint(x: p.x, y: p.y)])
            knob(p, round: true)
        }
    }

    /// Discs with a plus, to draw a line or a new node out of what is selected.
    private static func paintLinkHandles(_ controller: CanvasController, in context: CGContext) {
        guard !controller.isDragging else { return }
        let point = 1 / controller.viewport.zoom
        context.saveGState()
        for handle in controller.linkHandles {
            let p = controller.viewport.toBoard(handle)
            let disc = CGRect(x: p.x, y: p.y, width: 0, height: 0).insetBy(dx: -11 * point, dy: -11 * point)
            context.setFillColor(RGBA.blue.cgColor)
            context.fillEllipse(in: disc)
            context.setStrokeColor(CGColor(gray: 1, alpha: 1))
            context.setLineWidth(2 * point)
            context.setLineCap(.round)
            context.strokeLineSegments(between: [
                CGPoint(x: p.x - 5 * point, y: p.y), CGPoint(x: p.x + 5 * point, y: p.y),
                CGPoint(x: p.x, y: p.y - 5 * point), CGPoint(x: p.x, y: p.y + 5 * point),
            ])
        }
        context.restoreGState()
    }

    /// The cell that was tapped, and the cell a dragged item would drop into.
    private static func paintCells(_ controller: CanvasController, in context: CGContext) {
        let editor = controller.editor
        func outline(_ index: Int, of item: Item, width: Double) {
            guard case .table(let table) = item.content, table.cells.indices.contains(index) else { return }
            let cell = TableGrid(table).frame(row: index / table.columns, column: index % table.columns)
            let corners = [Handle.topLeft, .topRight, .bottomRight, .bottomLeft].map { handle in
                let p = handle.point(in: cell).rotated(by: item.rotation, around: item.frame.center)
                return CGPoint(x: p.x, y: p.y)
            }
            context.setLineWidth(width / controller.viewport.zoom)
            context.addLines(between: corners)
            context.closePath()
            context.strokePath()
        }
        if let drop = controller.dropCell, let item = editor.item(drop.table), case .table(let table) = item.content {
            outline(drop.row * table.columns + drop.column, of: item, width: 3)
        } else if editor.selection.count == 1, let item = editor.selectedItems.first {
            outline(controller.editingCell, of: item, width: 2)
        }
        context.setLineWidth(1 / controller.viewport.zoom)
    }

    /// The lasso loop and the laser trail: shown while the pointer is down, never saved.
    private static func paintTrails(_ controller: CanvasController, in context: CGContext) {
        let zoom = controller.viewport.zoom
        if controller.lassoPath.count > 1 {
            context.saveGState()
            context.setLineDash(phase: 0, lengths: [6 / zoom, 4 / zoom])
            context.addLines(between: controller.lassoPath.map { CGPoint(x: $0.x, y: $0.y) })
            context.closePath()
            context.strokePath()
            context.restoreGState()
        }
        if let spot = controller.eraserSpot {
            context.setStrokeColor(RGBA.gray.cgColor)
            context.strokeEllipse(in: spot.cgRect)
        }
        paintLaser(controller.laserTrail, zoom: zoom, in: context)
    }

    private static func paintLaser(_ trail: [Point], zoom: Double, in context: CGContext) {
        context.saveGState()
        context.setLineCap(.round)
        context.setLineWidth(5 / zoom)
        for (i, pair) in zip(trail, trail.dropFirst()).enumerated() {
            let fade = Double(i + 1) / Double(trail.count)
            context.setStrokeColor(RGBA(r: 1, g: 0.1, b: 0.1, a: fade).cgColor)
            context.strokeLineSegments(between: [CGPoint(x: pair.0.x, y: pair.0.y), CGPoint(x: pair.1.x, y: pair.1.y)])
        }
        if let tip = trail.last {
            context.setFillColor(RGBA.red.cgColor)
            context.fillEllipse(
                in: CGRect(x: tip.x - 5 / zoom, y: tip.y - 5 / zoom, width: 10 / zoom, height: 10 / zoom))
        }
        context.restoreGState()
    }
}
