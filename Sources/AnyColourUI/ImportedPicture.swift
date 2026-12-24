import AnyColourCanvas
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

#if canImport(AppKit)
    import AppKit
#endif

/// A picture from a stranger's file, checked before it goes on a board.
package struct ImportedPicture: Sendable {
    /// The most pixels one picture may have, so that a small file cannot unpack into all of memory.
    package static let pixelLimit = 100_000_000
    /// The same for all the pictures of one file together.
    static let totalPixelLimit = 400_000_000

    package let data: Data
    let image: CGImage

    package var pixels: Int { image.width * image.height }

    /// `nil` when `data` is not a whole picture of a kind this system can read, or is too large.
    package init?(_ data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let name = CGImageSourceGetType(source) as String?, let type = UTType(name)
        else {
            guard let drawn = Self.rasterise(data), let png = MediaFiles.png(drawn) else { return nil }
            (self.data, image) = (png, drawn)
            return
        }
        guard type.conforms(to: .image), CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int,
            width > 0, height > 0, width <= Self.pixelLimit / height, let decoded = Exporter.decode(data)
        else { return nil }
        (self.data, image) = (data, decoded)
    }

    /// Checks each file in turn, leaving out those that are no use.
    package static func read(_ files: [String: Data]) -> [String: Self] {
        var room = totalPixelLimit
        var good: [String: Self] = [:]
        for (name, bytes) in files {
            guard let picture = Self(bytes), picture.pixels <= room else { continue }
            room -= picture.pixels
            good[name] = picture
        }
        return good
    }

    #if canImport(AppKit)
        private static let drawingSides = 1_024.0...4_096.0

        /// Draws an SVG, sharp enough to be enlarged a little.
        private static func rasterise(_ data: Data) -> CGImage? {
            guard data.contains(Data("<svg".utf8)), let drawing = NSImage(data: data) else { return nil }
            let longest = max(drawing.size.width, drawing.size.height)
            guard longest.isFinite, longest > 0 else { return nil }
            let scale = min(max(longest * 2, drawingSides.lowerBound), drawingSides.upperBound) / longest
            let width = max(1, Int(drawing.size.width * scale))
            let height = max(1, Int(drawing.size.height * scale))
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            drawing.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
            return context.makeImage()
        }
    #else
        /// iPadOS has no call that draws an SVG from its bytes.
        private static func rasterise(_: Data) -> CGImage? { nil }
    #endif
}
