import AnyColourCanvas
import AnyColourCore
import CoreGraphics

extension CanvasPainter {
    private static let dropWidth = 3.0

    /// The titles of frames, the same size at any zoom, and an outline around the frame a dragged item will join.
    static func paintFrames(_ controller: CanvasController, dark: Bool, in context: CGContext) {
        let frames = controller.frames
        if frames.isEmpty { return }
        BoardRenderer(editing: controller.editingItem, dark: dark)
            .drawTitles(of: frames, on: controller.editor.board.background, unit: controller.unit, in: context)
        guard !controller.dropFrames.isEmpty else { return }
        context.setStrokeColor(RGBA.blue.cgColor)
        context.setLineWidth(dropWidth * controller.unit)
        for frame in frames where controller.dropFrames.contains(frame.id) {
            context.stroke(frame.frame.cgRect)
        }
    }
}
