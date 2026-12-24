import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Small picture files of every kind that can be written here, made once.
enum Pictures {
    static let png = encoded(.png)
    static let all: [Data] = [
        png, encoded(.jpeg), encoded(.gif), encoded(.tiff), encoded(.bmp), encoded(.heic), encoded(.ico), svg, pdf,
    ].filter { !$0.isEmpty }

    static let svg = Data(
        """
        <?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg" width="40" height="30" viewBox="0 0 40 30">\
        <defs><linearGradient id="g"><stop offset="0" stop-color="red"/></linearGradient></defs>\
        <g transform="translate(2 3) scale(1.5)"><rect x="1" y="2" width="20" height="10" fill="url(#g)"/>\
        <path d="M0 0L10 10Q20 5 30 10Z" stroke-width="2"/><text x="3" y="9" font-size="6">hi</text></g></svg>
        """.utf8)

    /// Two pages, with its table of contents left for the reader to rebuild.
    static let pdf = Data(
        """
        %PDF-1.4
        1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj
        2 0 obj <</Type /Pages /Kids [3 0 R 5 0 R] /Count 2 /MediaBox [0 0 60 40]>> endobj
        3 0 obj <</Type /Page /Parent 2 0 R /Contents 4 0 R /Rotate 0 /Resources <<>> >> endobj
        4 0 obj <</Length 44>> stream
        1 0 0 RG 3 w 5 5 m 50 30 l S 10 10 20 15 re f
        endstream endobj
        5 0 obj <</Type /Page /Parent 2 0 R /CropBox [5 5 30 30] /Contents 4 0 R /Resources <<>> >> endobj
        trailer <</Root 1 0 R /Size 6>>
        %%EOF
        """.utf8)

    private static func encoded(_ type: UTType) -> Data {
        let data = NSMutableData()
        guard
            let context = CGContext(
                data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return Data() }
        for i in 0..<32 {
            context.setFillColor(red: Double(i) / 32, green: 0.4, blue: 1 - Double(i) / 32, alpha: 1)
            context.fill(CGRect(x: i, y: i / 2, width: 9, height: 16))
        }
        guard let image = context.makeImage(),
            let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)
        else { return Data() }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : Data()
    }

    /// A PNG that says it is `width` by `height` with the checksum to match, however little it holds.
    static func claiming(width: UInt32, height: UInt32) -> Data {
        var bytes = [UInt8](png)
        guard bytes.count > 33 else { return png }
        func put(_ value: UInt32, at place: Int) {
            for i in 0..<4 { bytes[place + i] = UInt8(truncatingIfNeeded: value >> UInt32(24 - 8 * i)) }
        }
        put(width, at: 16)
        put(height, at: 20)
        put(checksum(bytes[12..<29]), at: 29)
        return Data(bytes)
    }

    private static func checksum(_ bytes: ArraySlice<UInt8>) -> UInt32 {
        var sum = ~UInt32(0)
        for byte in bytes {
            sum ^= UInt32(byte)
            for _ in 0..<8 { sum = sum.isMultiple(of: 2) ? sum >> 1 : (sum >> 1) ^ 0xEDB8_8320 }
        }
        return ~sum
    }
}
