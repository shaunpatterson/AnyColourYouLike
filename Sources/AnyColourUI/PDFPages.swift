import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum PDFPages {
    private static let pageLimit = 50

    /// Each page as PNG bytes, or `nil` when the data is not a PDF.
    static func render(_ data: Data) -> [Data]? {
        guard data.starts(with: Data("%PDF".utf8)), let provider = CGDataProvider(data: data as CFData),
            let document = CGPDFDocument(provider), document.numberOfPages > 0
        else { return nil }
        return (1...min(document.numberOfPages, pageLimit)).compactMap { number in
            document.page(at: number).flatMap(png)
        }
    }

    private static func png(_ page: CGPDFPage) -> Data? {
        let box = page.getBoxRect(.cropBox)
        let scale = 2.0
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: box.width * scale, height: box.height * scale))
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
