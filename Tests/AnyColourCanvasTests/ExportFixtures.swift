import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import AnyColourCanvas

/// A folder that goes away with the test.
final class ExportFolder: Sendable {
    let url = FileManager.default.temporaryDirectory.appending(path: "export-\(UUID().uuidString)")
    /// Everything in it, hidden files too.
    var names: [String] {
        get throws { try FileManager.default.subpathsOfDirectory(atPath: url.path).sorted() }
    }

    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }

    deinit {
        chmod(url.path, 0o755)
        try? FileManager.default.removeItem(at: url)
    }

    func file(_ name: String) -> URL { url.appending(path: name) }
}

enum ExportKind: CaseIterable {
    case pdf, png, svg, webPage

    @discardableResult
    func write(_ board: Board, to url: URL) async throws -> [ExportNote] {
        try await write(board, images: [:], to: url) { _ in }
    }

    @discardableResult
    func write(
        _ board: Board, images: sending Artwork, to url: URL, progress: @escaping ProgressReport
    ) async throws -> [ExportNote] {
        let export = BoardExport(board, images: images)
        return switch self {
        case .pdf: try await export.pdf(to: url, progress: progress)
        case .png: try await export.png(to: url, progress: progress)
        case .svg: try await export.svg(to: url, files: [:], progress: progress)
        case .webPage: try await export.webPage(to: url, files: [:], clips: [:], progress: progress)
        }
    }
}

/// A picture to look up points in.
struct Raster {
    static let space = CGColorSpace(name: CGColorSpace.sRGB)
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(width: Int, height: Int, _ draw: (CGContext) -> Void) throws {
        let colors = try #require(Self.space)
        let context = try #require(CGContext.screenBitmap(width: width, height: height, space: colors))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        draw(context)
        let start = try #require(context.data)
        // Rows can have something after them.
        bytes = (0..<height).flatMap { y in
            UnsafeRawBufferPointer(start: start + y * context.bytesPerRow, count: width * 4)
        }
        (self.width, self.height) = (width, height)
    }

    init(_ image: CGImage) throws {
        try self.init(width: image.width, height: image.height) {
            $0.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
    }

    init(png: URL) throws { try self.init(#require(Exporter.decode(Data(contentsOf: png)))) }

    init(page: CGPDFPage, width: Int, height: Int) throws {
        let box = page.getBoxRect(.mediaBox)
        try self.init(width: width, height: height) {
            $0.scaleBy(x: Double(width) / box.width, y: Double(height) / box.height)
            $0.drawPDFPage(page)
        }
    }

    /// Blue, green and red at a place given as a part of the width and the height.
    func color(_ x: Double, _ y: Double) -> [UInt8] {
        let i = (Int(y * Double(height)) * width + Int(x * Double(width))) * 4
        return Array(bytes[i..<(i + 3)])
    }

    func isDark(_ x: Double, _ y: Double) -> Bool { color(x, y).allSatisfy { $0 < 100 } }

    /// How many pixels are nothing like those of the other.
    func clashes(with other: Self) -> Int {
        guard bytes.count == other.bytes.count else { return .max }
        return stride(from: 0, to: bytes.count, by: 4).count { i in
            (i..<(i + 3)).contains { abs(Int(bytes[$0]) - Int(other.bytes[$0])) > 96 }
        }
    }

    /// The share of the picture that differs by more than `most` levels.
    func share(unlike other: Self, by most: Int) -> Double {
        guard bytes.count == other.bytes.count else { return 1 }
        let count = stride(from: 0, to: bytes.count, by: 4).count { i in
            (i..<(i + 3)).contains { abs(Int(bytes[$0]) - Int(other.bytes[$0])) > most }
        }
        return Double(count) / Double(width * height)
    }
}

extension Raster {
    var png: Data? {
        let data = NSMutableData()
        guard let provider = CGDataProvider(data: Data(bytes) as CFData), let space = Self.space,
            let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGBitmapInfo(
                    rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
            let file = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(file, image, nil)
        return CGImageDestinationFinalize(file) ? data as Data : nil
    }

    static func image(_ color: CGColor) throws -> CGImage {
        let colors = try #require(space)
        let context = try #require(CGContext.screenBitmap(width: 20, height: 20, space: colors))
        context.setFillColor(color)
        context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        return try #require(context.makeImage())
    }
}
