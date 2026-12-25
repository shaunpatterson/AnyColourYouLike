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
        // Making an ink takes about as long as making the rest of a stroke, and most strokes have that of the last.
        var last: (stroke: Stroke, ink: PKInk)?
        return PKDrawing(
            strokes: strokes.map { stroke in
                if let last, last.stroke.inkType == stroke.inkType, last.stroke.color == stroke.color {
                    return stroke.pkStroke(with: last.ink)
                }
                let ink = stroke.pkInk
                last = (stroke, ink)
                return stroke.pkStroke(with: ink)
            })
    }

    /// Rasterises `rect` of the drawing at `scale` pixels per point, or returns `nil` when `SpareThread.current` is
    /// missing.
    ///
    /// Main actor only: PencilKit's renderer waits on background work, and calling it from several
    /// concurrency-pool threads at once starves that work and deadlocks.
    @MainActor
    public static func image(_ drawing: PKDrawing, in rect: CGRect, scale: CGFloat) -> CGImage? {
        guard SpareThread.current.isThere() else { return nil }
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
