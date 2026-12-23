import AnyColourCanvas
import AnyColourCore
import CoreGraphics

/// Draws the board plus selection, guides and whatever is being dragged.
@MainActor
enum CanvasPainter {
    private static let handleSize = 10.0

    static func paint(
        _ controller: CanvasController, images: [String: CGImage], size: CGSize, pixelScale: Double,
        in context: CGContext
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
        BoardRenderer(images: images, scale: viewport.zoom * pixelScale, editing: controller.editingItem)
            .draw(board, visible: visible, in: context)

        let accent = RGBA.blue.cgColor
        let hairline = 1 / viewport.zoom
        context.setLineWidth(hairline)
        context.setStrokeColor(accent)
        for item in editor.selectedItems { context.stroke(item.frame.cgRect) }
        if let frame = editor.selectionFrame {
            context.stroke(frame.cgRect)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            let side = handleSize / viewport.zoom
            for handle in Handle.allCases {
                let p = handle.point(in: frame)
                let rect = CGRect(x: p.x - side / 2, y: p.y - side / 2, width: side, height: side)
                context.fill(rect)
                context.stroke(rect)
            }
        }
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
}
