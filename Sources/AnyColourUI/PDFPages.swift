import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

package enum PDFPages {
    private static let pageLimit = 50
    /// Longest side of a page in pixels: a small file can claim to be a page of any size.
    private static let sideLimit = 8_192.0

    /// Each page as PNG bytes, or `nil` when the data is not a PDF.
    package static func render(_ data: Data) -> [Data]? {
        guard data.starts(with: Data("%PDF".utf8)), let provider = CGDataProvider(data: data as CFData),
            let document = CGPDFDocument(provider), document.numberOfPages > 0
        else { return nil }
        return (1...min(document.numberOfPages, pageLimit)).compactMap { number in
            document.page(at: number).flatMap(png)
        }
    }

    private static func png(_ page: CGPDFPage) -> Data? {
        let box = page.getBoxRect(.cropBox)
        let scale = min(2, sideLimit / max(box.width, box.height))
        let (width, height) = ((box.width * scale).rounded(.down), (box.height * scale).rounded(.down))
        guard width >= 1, height >= 1, max(width, height) <= sideLimit,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.drawPDFPage(page)
        let result = NSMutableData()
        guard let image = context.makeImage(),
            let destination = CGImageDestinationCreateWithData(result, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? result as Data : nil
    }
}
