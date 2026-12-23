import AnyColourCore
import PencilKit

#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

/// Draws stored ink through PencilKit, so a committed item looks like it did while being written.
public enum InkRenderer {
    public static func drawing(_ strokes: [Stroke]) -> PKDrawing {
        PKDrawing(strokes: strokes.map(\.pkStroke))
    }

    /// Rasterises `rect` of the drawing at `scale` pixels per point.
    ///
    /// Main actor only: PencilKit's renderer waits on background work, and calling it from several
    /// concurrency-pool threads at once starves that work and deadlocks.
    @MainActor
    public static func image(_ drawing: PKDrawing, in rect: CGRect, scale: CGFloat) -> CGImage? {
        // PencilKit recolours ink to suit the current appearance. Always render the stored colours.
        #if canImport(UIKit)
            var image: CGImage?
            UITraitCollection(userInterfaceStyle: .light)
                .performAsCurrent { image = drawing.image(from: rect, scale: scale).cgImage }
            return image
        #else
            var image: CGImage?
            NSAppearance(named: .aqua)?
                .performAsCurrentDrawingAppearance {
                    image = drawing.image(from: rect, scale: scale)
                        .cgImage(forProposedRect: nil, context: nil, hints: nil)
                }
            return image
        #endif
    }
}
