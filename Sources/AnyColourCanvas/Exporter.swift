import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Small pictures of boards, and reading pictures from files. `BoardExport` writes whole boards.
public enum Exporter {
    public enum Failure: Error, Equatable, LocalizedError {
        case nothingToExport, cannotWrite, tooFarApart, missingInk

        public var errorDescription: String? {
            switch self {
            case .nothingToExport: "Nothing to export."
            case .cannotWrite: "The file could not be made."
            case .tooFarApart: "The items are too far apart to fit in one picture."
            case .missingInk: "Some ink could not be drawn."
            }
        }
    }

    private static let margin = 24.0
    /// Longest side of an exported PNG, to bound memory.
    static let pixelLimit = 8_192.0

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
        var renderer = BoardRenderer(images: images, scale: scale)
        renderer.shadowUnit = CGSize(width: scale, height: -scale)
        guard renderer.draw(plain, visible: area, in: context) else { throw Failure.missingInk }
        renderer.drawTitles(plain, in: context)
        let data = NSMutableData()
        guard let image = context.makeImage(),
            let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw Failure.cannotWrite }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw Failure.cannotWrite }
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
