import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO

/// Makes the pictures of a board no larger than they need to be.
public enum SmallerPicture {
    private static let quality = 0.9
    /// From this orientation on, a picture lies on its side.
    private static let firstTurned = 5

    /// The picture with fewer pixels, or `nil` if it needs all it has, or would hardly take less.
    ///
    /// It stays what it was: a JPEG stays a JPEG, and its transparency, colors, orientation and other notes come
    /// along. Its shape stays the same too, so that whatever was drawn on it is still in the right place.
    @concurrent
    public static func make(from data: Data, shownAs pictures: [Picture]) async -> Data? {
        autoreleasepool {
            // Something that moves would stand still.
            guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) == 1,
                let type = CGImageSourceGetType(source), let size = size(of: source),
                let side = EnoughDetail.longestSide(width: size.width, height: size.height, shownAs: pictures)
            else { return nil }
            let result = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(result, type, 1, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageDestinationImageMaxPixelSize: side, kCGImageDestinationLossyCompressionQuality: quality,
                kCGImageDestinationPreserveGainMap: true,
            ]
            CGImageDestinationAddImageFromSource(destination, source, 0, options as CFDictionary)
            guard CGImageDestinationFinalize(destination),
                EnoughDetail.isWorthwhile(result.length, insteadOf: data.count), Exporter.decode(result as Data) != nil
            else { return nil }
            return result as Data
        }
    }

    /// As it is seen, the right way up.
    private static func size(of source: CGImageSource) -> (width: Int, height: Int)? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let isTurned = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= firstTurned
        return isTurned ? (height, width) : (width, height)
    }
}

public extension Exporter {
    /// A small copy of a picture, the right way up.
    static func thumbnail(of data: Data, side: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        return CGImageSourceCreateWithData(data as CFData, nil)
            .flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, options as CFDictionary) }
    }
}
