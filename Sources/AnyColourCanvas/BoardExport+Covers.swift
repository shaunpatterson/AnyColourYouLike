import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// What a file shows of what is under covers.
public enum CoverChoice: Sendable {
    /// The covers, and nothing of what is under them, not even for somebody who searches the file.
    case covered
    /// The board as if it had no covers.
    case revealed
}

public extension BoardExport {
    /// A board with covers, ready to be written.
    init(_ board: Board, images: Artwork, covers: CoverChoice) {
        self.init(board, images: images, covers: .some(covers))
    }
}

extension BoardExport.Content {
    /// Takes out what covers hide. Drawing a cover over words is not enough: they would still be in a PDF for anyone
    /// to select.
    @MainActor
    func withoutCovered(needsAllInk: Bool) async throws -> Self {
        var cutter = CoverCutter(board: board, images: Artwork(source), needsAllInk: needsAllInk)
        try await cutter.cut()
        return Self(board: cutter.board, source: cutter.images.source(for: cutter.board), made: cutter.made)
    }
}

extension Board {
    /// Only what no cover touches.
    var inTheOpen: Self {
        var open = self
        open.items = underCovers.filter(\.covers.isEmpty).map(\.item)
        return open
    }
}

private extension Board {
    /// Each item, back to front, with the covers that are over part of it.
    var underCovers: [(item: Item, covers: [Item])] {
        var covers: [Item] = []
        // From the front, so that the covers above each item are known.
        let found = items.reversed().map { item in
            defer { if item.isCover, isVisible(item) { covers.append(item) } }
            guard !item.isContainer, item.holdsAnswers else { return (item, [Item]()) }
            return (item, covers.filter { $0.bounds.shares(with: item.reach) })
        }
        return found.reversed()
    }
}

/// Makes pictures of what is partly hidden.
@MainActor
private struct CoverCutter {
    /// Pixels for each board unit, or fewer for something very large.
    private static let scale = 3.0
    private static let longestSide = 4_096.0

    private(set) var board: Board
    private(set) var images: Artwork
    private(set) var made: [String: Data] = [:]
    private let needsAllInk: Bool

    init(board: Board, images: Artwork, needsAllInk: Bool) {
        (self.board, self.images, self.needsAllInk) = (board, images, needsAllInk)
    }

    mutating func cut() async throws {
        var kept: [Item] = []
        for (item, above) in board.underCovers {
            if above.isEmpty {
                kept.append(item)
            } else if !above.contains(where: { $0.hides(item.reach) }),
                let rest = try await picture(of: item, without: above)
            {
                kept.append(rest)
            }
        }
        board.items = kept
    }

    /// The item as a picture, clear where the covers are.
    private mutating func picture(of item: Item, without covers: [Item]) async throws -> Item? {
        let area = item.extent
        let sharpness = min(Self.scale, Self.longestSide / max(area.width, area.height))
        let (width, height) = (Int((area.width * sharpness).rounded(.up)), Int((area.height * sharpness).rounded(.up)))
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext.screenBitmap(width: width, height: height, space: space)
        else { return nil }
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: sharpness, y: -sharpness)
        context.translateBy(x: -area.x, y: -area.y)
        var alone = board
        (alone.items, alone.background, alone.showsGrid) = ([item], RGBA(r: 0, g: 0, b: 0, a: 0), false)
        let renderer = BoardRenderer(images: images, scale: sharpness)
        func draw() -> Bool {
            // Half of it may be there from the last time.
            context.clear(area.insetBy(-1).cgRect)
            return renderer.draw(alone, visible: area, in: context)
        }
        if needsAllInk { try await SpareThread.current.insist(draw) } else { _ = draw() }
        context.setBlendMode(.clear)
        for cover in covers {
            context.saveGState()
            BoardRenderer.turn(context, for: cover)
            context.addPath(cover.outline)
            context.fillPath()
            context.restoreGState()
        }
        guard let image = context.makeImage(), let data = Self.png(image) else { return nil }
        let asset = "uncovered-\(item.id.uuidString)"
        images[asset] = image
        made[asset] = data
        let frame = Rect(x: area.x, y: area.y, width: Double(width) / sharpness, height: Double(height) / sharpness)
        return Item(
            id: item.id, content: .picture(Picture(frame: frame, asset: asset)), meta: ItemMeta(layer: item.meta.layer))
    }

    private static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

private extension Item {
    /// Whether anybody could learn something from it. A line or an empty box gives nothing away.
    var holdsAnswers: Bool {
        switch content {
        case .shape(let shape): !shape.text.isEmpty || meta.comment != nil
        case .connector(let line): line.label?.isEmpty == false || meta.comment != nil
        case .ink, .sticky, .text, .picture, .table, .link, .file, .board: true
        }
    }

    /// Where there may be anything of it to see. That is its box, unless its words go on beyond it.
    var reach: Rect {
        func fits(_ text: String, _ style: TextStyle, _ formatting: TextFormatting?, _ frame: Rect) -> Bool {
            !TextLayout.isNeeded(for: style, formatting) && BoardRenderer.fits(text, style, in: frame)
        }
        let isInside =
            switch content {
            case .shape(let shape): fits(shape.text, shape.textStyle, shape.formatting, shape.frame)
            case .sticky(let note): fits(note.text, note.textStyle, note.formatting, note.frame)
            case .text(let box): fits(box.text, box.style, box.formatting, box.frame)
            default: false
            }
        return isInside ? bounds : extent
    }

    /// The edge of a cover.
    var outline: CGPath {
        if case .shape(let shape) = content { shape.cgPath } else { CGPath(rect: frame.cgRect, transform: nil) }
    }

    /// Whether a cover leaves nothing of `area` showing.
    func hides(_ area: Rect) -> Bool {
        let corners = [(area.minX, area.minY), (area.maxX, area.minY), (area.maxX, area.maxY), (area.minX, area.maxY)]
        // Covers have no holes or dents that matter: with all four corners inside, everything is.
        return corners.allSatisfy { x, y in
            let corner = Point(x: x, y: y).rotated(by: -rotation, around: frame.center)
            return outline.contains(CGPoint(x: corner.x, y: corner.y))
        }
    }
}

private extension Rect {
    func shares(with o: Self) -> Bool { minX < o.maxX && o.minX < maxX && minY < o.maxY && o.minY < maxY }
}
