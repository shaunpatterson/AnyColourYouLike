import AnyColourCanvas
import AnyColourCore
import CoreGraphics

/// Draws the board plus selection, guides and whatever is being dragged.
@MainActor
enum CanvasPainter {
    private static let handleSize = 10.0

    static func paint(
        _ controller: CanvasController, images: [String: CGImage], size: CGSize, pixelScale: Double,
        dark: Bool, in context: CGContext
    ) {
        let viewport = controller.viewport
        let editor = controller.editor
        let visible = Rect(viewport.origin, viewport.toBoard(Point(x: size.width, y: size.height)))
        context.saveGState()
        context.scaleBy(x: viewport.zoom, y: viewport.zoom)
        context.translateBy(x: -viewport.origin.x, y: -viewport.origin.y)

        var board = editor.board
        if let stroke = controller.liveStroke { board.items.append(Item(content: .ink([stroke]))) }
        if let connector = controller.connectorPreview { board.items.append(Item(content: .connector(connector))) }
        BoardRenderer(
            images: images, scale: viewport.zoom * pixelScale, editing: controller.editingItem, dark: dark
        )
        .draw(board, visible: visible, in: context)

        let accent = RGBA.blue.cgColor
        let hairline = 1 / viewport.zoom
        context.setLineWidth(hairline)
        context.setStrokeColor(accent)
        paintSelection(controller, in: context)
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
        context.restoreGState()
    }

    /// Outlines and drag handles, sized in view points whatever the zoom.
    private static func paintSelection(_ controller: CanvasController, in context: CGContext) {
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
        for item in editor.selectedItems { context.stroke(item.bounds.cgRect) }
        guard let frame = editor.selectionFrame else { return }
        context.stroke(frame.cgRect)
        for handle in Handle.allCases { knob(handle.point(in: frame), round: false) }
        if let handle = controller.rotationHandle {
            let p = controller.viewport.toBoard(handle)
            context.strokeLineSegments(between: [CGPoint(x: frame.midX, y: frame.minY), CGPoint(x: p.x, y: p.y)])
            knob(p, round: true)
        }
    }
}
