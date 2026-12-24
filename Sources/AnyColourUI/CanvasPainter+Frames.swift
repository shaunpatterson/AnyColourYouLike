import AnyColourCanvas
import AnyColourCore
import CoreGraphics

extension CanvasPainter {
    private static let dropWidth = 3.0

    /// The titles of frames, the same size at any zoom, and an outline around the frame a dragged item will join.
    static func paintFrames(_ controller: CanvasController, dark: Bool, in context: CGContext) {
        let frames = controller.frames
        if !frames.isEmpty {
            BoardRenderer(editing: controller.editingItem, dark: dark)
                .drawTitles(of: frames, on: controller.editor.board.background, unit: controller.unit, in: context)
        }
        guard !controller.dropFrames.isEmpty else { return }
        context.setStrokeColor(RGBA.blue.cgColor)
        context.setLineWidth(dropWidth * controller.unit)
        for item in controller.dropFrames.compactMap(controller.editor.item) {
            context.saveGState()
            BoardRenderer.turn(context, for: item)
            context.stroke(item.frame.cgRect)
            context.restoreGState()
        }
    }
}
