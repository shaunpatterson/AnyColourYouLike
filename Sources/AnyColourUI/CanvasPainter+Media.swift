import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

extension CanvasPainter {
    /// Draws what belongs in front of a playing card, within the card's outline: a video is shown over the canvas.
    static func paint(
        _ controller: CanvasController, inFrontOf id: UUID, images: [String: CGImage], pixelScale: Double,
        dark: Bool, in context: CGContext
    ) {
        let viewport = controller.viewport
        guard let item = controller.editor.item(id) else { return }
        let outline = MediaPlacement(of: item, viewport: viewport).corners.map { CGPoint(x: $0.x, y: $0.y) }
        context.saveGState()
        context.addLines(between: outline)
        context.closePath()
        context.clip()
        enterBoard(viewport, in: context)
        let clip = context.boundingBoxOfClipPath
        if !clip.isEmpty {
            let visible = Rect(x: clip.minX, y: clip.minY, width: clip.width, height: clip.height)
            var renderer = BoardRenderer(
                images: images, scale: viewport.zoom * pixelScale, editing: controller.editingItem, dark: dark)
            renderer.editingCell = controller.editingCell
            renderer.draw(boardBeingDrawn(controller), inFrontOf: item, visible: visible, in: context)
            paintFrames(controller, dark: dark, in: context)
            paintMarks(controller, visible: visible, in: context)
        }
        context.restoreGState()
    }
}
