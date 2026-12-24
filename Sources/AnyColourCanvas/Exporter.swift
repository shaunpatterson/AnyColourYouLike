import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Writes boards to files other apps can open.
public enum Exporter {
    public enum Failure: Error { case nothingToExport, cannotWrite }

    private static let margin = 24.0
    /// Longest side of an exported PNG, to bound memory.
    static let pixelLimit = 8_192.0
    /// The most pixels the ink on one page of a PDF may take up. Everything else on the page has no pixels.
    private static let pageArea = Double(1 << 26)
    /// And along its longest side, for a page that is nothing but long.
    private static let pageSide = Double(1 << 17)

    /// The area covering every item, with a margin.
    public static func contentRect(_ board: Board) -> Rect? {
        guard let first = board.items.first else { return nil }
        return board.items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }.insetBy(-margin)
    }

    @MainActor
    public static func png(
        _ board: Board, rect: Rect? = nil, images: Artwork = [:], longestSide: Double? = nil
    ) throws -> Data {
        guard let area = rect ?? contentRect(board), area.width > 0, area.height > 0 else {
            throw Failure.nothingToExport
        }
        let scale = min(2, (longestSide ?? pixelLimit) / max(area.width, area.height))
        let width = Int((area.width * scale).rounded(.up))
        let height = Int((area.height * scale).rounded(.up))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw Failure.cannotWrite }
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -area.x, y: -area.y)
        var plain = board
        plain.showsGrid = false
        let renderer = BoardRenderer(images: images, scale: scale)
        renderer.draw(plain, visible: area, in: context)
        renderer.drawTitles(plain, in: context)
        let data = NSMutableData()
        guard let image = context.makeImage(),
            let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw Failure.cannotWrite }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw Failure.cannotWrite }
        return data as Data
    }

    /// One page per scene, or a single page of everything when there are no scenes.
    @MainActor
    public static func pdf(_ board: Board, images: Artwork = [:]) throws -> Data {
        let pages = board.scenes.isEmpty ? [contentRect(board)].compactMap(\.self) : board.scenes.map(\.rect)
        guard !pages.isEmpty else { throw Failure.nothingToExport }
        var plain = board
        plain.showsGrid = false
        return try document(pages, size: \.cgRect.size) { page, context in
            context.translateBy(x: -page.x, y: -page.y)
            context.clip(to: page.cgRect)
            let scale = min(
                2, (pageArea / max(1, page.width * page.height)).squareRoot(),
                pageSide / max(1, page.width, page.height))
            var renderer = BoardRenderer(images: images, scale: scale)
            renderer.outlines = true
            renderer.draw(plain, visible: page, in: context)
            renderer.drawTitles(plain, in: context)
        }
    }

    /// A PDF with a page for each of `pages`, drawn with its origin at the top left and y pointing down.
    @MainActor
    static func document<Page>(
        _ pages: [Page], size: (Page) -> CGSize, draw: (Page, CGContext) -> Void
    ) throws -> Data {
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: nil, nil)
        else { throw Failure.cannotWrite }
        for page in pages {
            var box = CGRect(origin: .zero, size: size(page))
            let boxData = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
            context.beginPDFPage([kCGPDFContextMediaBox: boxData] as CFDictionary)
            context.translateBy(x: 0, y: box.height)
            context.scaleBy(x: 1, y: -1)
            draw(page, context)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    /// The picture the right way up, as its orientation tag says, and no larger than a board needs.
    public static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Double,
            let height = properties[kCGImagePropertyPixelHeight] as? Double
        else { return nil }
        // Most pictures need neither turning nor shrinking: decode those as they are.
        let upright = (properties[kCGImagePropertyOrientation] as? Int ?? 1) == 1
        if upright, max(width, height) <= pixelLimit { return CGImageSourceCreateImageAtIndex(source, 0, nil) }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: min(pixelLimit, max(width, height)),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
