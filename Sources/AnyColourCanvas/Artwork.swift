import AnyColourCore
import CoreGraphics
import Foundation

/// What the pictures of a board look like, by asset name: images, and PDFs whose pages are drawn as they are needed.
public struct Artwork: ExpressibleByDictionaryLiteral {
    private var images: [String: CGImage]
    private var pdfs: [String: PDFFile] = [:]

    public init(_ images: [String: CGImage] = [:]) { self.images = images }

    public init(dictionaryLiteral elements: (String, CGImage)...) {
        self.init(Dictionary(elements) { first, _ in first })
    }

    /// The image called `asset`; `nil` for a PDF.
    public subscript(asset: String) -> CGImage? {
        get { images[asset] }
        set { images[asset] = newValue }
    }

    public var count: Int { images.count + pdfs.count }
    public var isEmpty: Bool { images.isEmpty && pdfs.isEmpty }
    public var keys: Set<String> { Set(images.keys).union(pdfs.keys) }

    public var hasPDFs: Bool { !pdfs.isEmpty }

    public func contains(_ asset: String) -> Bool { images[asset] != nil || pdfs[asset] != nil }

    public func pdf(_ asset: String) -> PDFFile? { pdfs[asset] }

    /// Takes in a stored file. False when it is not something to look at.
    @discardableResult
    public mutating func add(_ data: Data, as asset: String) -> Bool {
        if let file = try? PDFFile(data) {
            pdfs[asset] = file
        } else if let image = Exporter.decode(data) {
            images[asset] = image
        }
        return contains(asset)
    }

    public mutating func add(_ file: PDFFile, as asset: String) { pdfs[asset] = file }

    /// Everything here in a form that another thread can make its own artwork from.
    struct Source: Sendable {
        var images: [String: CGImage] = [:]
        var pdfs: [String: Data] = [:]
    }

    /// Only what `board` shows.
    func source(for board: Board) -> Source {
        var source = Source()
        for asset in Set(board.assets) {
            if let image = images[asset] { source.images[asset] = image }
            if let file = pdfs[asset] { source.pdfs[asset] = file.data }
        }
        return source
    }

    init(_ source: Source) {
        images = source.images
        pdfs = source.pdfs.compactMapValues { try? PDFFile($0) }
    }

    /// Adds the images that are not there yet.
    public mutating func merge(_ more: [String: CGImage]) { images.merge(more) { known, _ in known } }

    /// Reads the pictures of `board` that `read` can find.
    @concurrent
    public static func of(
        _ board: Board, read: @Sendable (String) async throws -> Data
    ) async rethrows -> sending Self {
        var artwork = Self()
        for case .picture(let picture) in board.items.map(\.content) where !artwork.contains(picture.asset) {
            artwork.add(try await read(picture.asset), as: picture.asset)
        }
        return artwork
    }
}
