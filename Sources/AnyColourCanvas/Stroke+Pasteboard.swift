import AnyColourCore
import Foundation
import PencilKit

public extension Stroke {
    /// What Notes, Freeform and other apps with PencilKit call the ink they put on the pasteboard.
    static let pasteboardType = "com.apple.drawing"
    /// A page of small writing has some thousands.
    private static let pasteLimit = 20_000

    /// The strokes of a drawing copied in another app. Empty when it cannot be read or holds nothing to draw.
    static func strokes(fromPencilKit data: Data) -> [Self] {
        guard let drawing = try? PKDrawing(data: data), drawing.strokes.count <= pasteLimit else { return [] }
        return drawing.strokes.map(Self.init).filter(Handwriting.isDrawable)
    }
}
