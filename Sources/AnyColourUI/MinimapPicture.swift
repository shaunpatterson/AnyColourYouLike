import AnyColourCore
import CoreGraphics

/// The items of a board in miniature, drawn again only when the board or what is in view of the map changes:
/// scrolling a board of thousands of items would otherwise draw them all for every step.
@MainActor
final class MinimapPicture {
    private struct Key: Equatable {
        var editor: ObjectIdentifier
        var revision: Int
        var world: Rect
    }

    /// Twice the size shown, for sharp screens.
    static let pixelScale = 2.0
    private static let strength = 0.6

    private var key: Key?
    private var image: CGImage?

    /// Black shapes to tint, `scale` points to a board unit.
    func image(of editor: Editor, world: Rect, scale: Double) -> CGImage? {
        let next = Key(editor: ObjectIdentifier(editor), revision: editor.revision, world: world)
        if next != key { (key, image) = (next, Self.draw(editor.visibleBounds, world, scale)) }
        return image
    }

    private static func draw(_ boxes: [Rect], _ world: Rect, _ scale: Double) -> CGImage? {
        let width = Int((world.width * scale * pixelScale).rounded(.up))
        let height = Int((world.height * scale * pixelScale).rounded(.up))
        guard width > 0, height > 0,
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: pixelScale, y: -pixelScale)
        context.setFillColor(gray: 0, alpha: strength)
        for box in boxes {
            context.fill(
                CGRect(
                    x: (box.x - world.x) * scale, y: (box.y - world.y) * scale, width: max(1, box.width * scale),
                    height: max(1, box.height * scale)))
        }
        return context.makeImage()
    }
}
