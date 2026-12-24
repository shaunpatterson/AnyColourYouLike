import AnyColourCore
import CoreGraphics
import Foundation

public extension Exporter {
    /// The most pixels to the point for ink, which is drawn as an image.
    private static let inkDetail = 3.0

    /// The PDF pages on a board, each the size it was in its own file, with whatever is in front of it on the board.
    ///
    /// Files come in the order they were added, and their pages in order. `chosen` limits it to those pages.
    @MainActor
    static func annotatedPDF(_ board: Board, images: Artwork, chosen: Set<UUID>? = nil) throws -> Data {
        let sheets = sheets(of: board, images: images).filter { chosen?.contains($0.item.id) ?? true }
        guard !sheets.isEmpty else { throw Failure.nothingToExport }
        return try document(sheets, size: \.size) { sheet, context in
            let frame = sheet.item.frame
            context.scaleBy(x: sheet.size.width / frame.width, y: sheet.size.height / frame.height)
            context.translateBy(x: -frame.x, y: -frame.y)
            // Upright, however the page is turned on the board.
            var upright = sheet.item
            upright.rotation = -sheet.item.rotation
            BoardRenderer.turn(context, for: upright)
            var part = Board(id: board.id, title: board.title, showsGrid: false)
            let area = sheet.item.bounds
            part.items = [sheet.item] + board.items(inFrontOf: sheet.item.id).filter { $0.bounds.intersects(area) }
            let detail = max(sheet.size.width / frame.width, sheet.size.height / frame.height) * inkDetail
            var renderer = BoardRenderer(
                images: images, scale: min(detail, pixelLimit / max(area.width, area.height)))
            renderer.outlines = true
            renderer.draw(part, visible: area, in: context)
        }
    }

    /// A page of a PDF on the board and the size it is written at.
    private struct Sheet {
        let item: Item
        let page: Int
        let file: Int
        let size: CGSize
    }

    private static func sheets(of board: Board, images: Artwork) -> [Sheet] {
        var files: [String: Int] = [:]
        return board.visibleItems.compactMap { item -> Sheet? in
            guard case .picture(let picture) = item.content, item.frame.width > 0, item.frame.height > 0,
                let size = images.pdf(picture.asset)?.size(ofPage: picture.page ?? 1)
            else { return nil }
            let file = files[picture.asset] ?? files.count
            files[picture.asset] = file
            let crop = picture.pageCrop
            return Sheet(
                item: item, page: picture.page ?? 1, file: file,
                size: CGSize(width: size.width * crop.width, height: size.height * crop.height))
        }
        .enumerated()
        .sorted { ($0.element.file, $0.element.page, $0.offset) < ($1.element.file, $1.element.page, $1.offset) }
        .map(\.element)
    }
}
