import AnyColourCore
import PencilKit

public extension InkRenderer {
    /// Whether ink comes out at all. The system may keep an app that is not on screen from using the graphics
    /// processor, and an empty picture would be all there is to show for it.
    @MainActor
    static func comesOut() -> Bool {
        let points = [5.0, 10, 15].map { place in
            PKStrokePoint(
                location: CGPoint(x: place, y: 10), timeOffset: place / 100, size: CGSize(width: 8, height: 8),
                opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let stroke = PKStroke(
            ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: .distantPast))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext.screenBitmap(width: 20, height: 20, space: space),
            let picture = image(PKDrawing(strokes: [stroke]), in: CGRect(x: 0, y: 0, width: 20, height: 20), scale: 1)
        else { return false }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: 20, height: 20))
        guard let start = context.data else { return false }
        return UnsafeRawBufferPointer(start: start, count: context.bytesPerRow * context.height).contains { $0 != 0 }
    }
}
