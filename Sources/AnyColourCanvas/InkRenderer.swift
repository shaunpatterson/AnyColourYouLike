import AnyColourCore
import PencilKit

/// Draws stored ink through PencilKit, so a committed item looks like it did while being written.
public enum InkRenderer {
    public static func drawing(_ strokes: [Stroke]) -> PKDrawing {
        PKDrawing(strokes: strokes.map(\.pkStroke))
    }

    /// Rasterises `rect` of the drawing at `scale` pixels per point.
    public static func image(_ drawing: PKDrawing, in rect: CGRect, scale: CGFloat) -> CGImage? {
        let image = drawing.image(from: rect, scale: scale)
        #if canImport(UIKit)
            return image.cgImage
        #else
            return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #endif
    }
}
