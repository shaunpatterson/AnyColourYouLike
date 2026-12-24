import CoreGraphics
import Testing

/// What `draw` puts on a screen of `size` points, as red, green, blue and alpha a pixel.
func screenPicture(_ size: CGSize, pixelScale: Int, draw: (CGContext) -> Void) throws -> [UInt8] {
    let (width, height) = (Int(size.width) * pixelScale, Int(size.height) * pixelScale)
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.translateBy(x: 0, y: Double(height))
    context.scaleBy(x: Double(pixelScale), y: -Double(pixelScale))
    draw(context)
    let start = try #require(context.data)
    return Array(UnsafeRawBufferPointer(start: start, count: width * 4 * height))
}
