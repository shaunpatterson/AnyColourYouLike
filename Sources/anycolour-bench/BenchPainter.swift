import AnyColourCanvas
import AnyColourCore
import AnyColourUI
import CoreGraphics

@MainActor
struct BenchPainter {
    private let painter = CanvasPainter()
    /// Whether fingers are still pinching.
    var isPinching: Bool {
        get { painter.isZooming }
        nonmutating set { painter.isZooming = newValue }
    }

    func paint(_ controller: CanvasController, size: CGSize, pixelScale: Double, in context: CGContext) {
        painter.paint(controller, images: [:], size: size, pixelScale: pixelScale, dark: false, in: context)
    }
}
