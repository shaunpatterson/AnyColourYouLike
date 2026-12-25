import AnyColourCore
import CoreGraphics
import Foundation

extension BoardExport {
    /// The most pixels to the point for ink, which is drawn as an image.
    private static let inkDetail = 3.0

    /// The PDF pages on a board, each the size it was in its own file, with whatever is in front of it on the board.
    ///
    /// Files come in the order they were added, and their pages in order. `chosen` limits it to those pages.
    @concurrent
    public func annotatedPDF(
        to url: URL, pages chosen: Set<UUID>? = nil, progress: @escaping ProgressReport
    ) async throws -> [ExportNote] {
        let content = try await content()
        let (board, artwork) = (content.board, Artwork(content.source))
        let pages = Self.pages(of: board, images: artwork).filter { chosen?.contains($0.item.id) ?? true }
        func scene(_ index: Int) -> BoardRenderer.Scene {
            let item = pages[index].item
            var part = Board(id: board.id, title: board.title, showsGrid: false)
            let area = item.bounds
            part.items = [item] + board.items(inFrontOf: item.id).filter { $0.bounds.intersects(area) }
            return BoardRenderer.Scene(board: part, index: BoardIndex(part.items))
        }
        let sheets = try pages.map(Self.sheet)
        return try await write(sheets, to: url, artwork, titles: nil, progress: progress, scene: scene)
    }

    private static func sheet(_ page: Page) throws -> Sheet {
        let frame = page.item.frame
        let (across, down) = (page.size.width / frame.width, page.size.height / frame.height)
        let area = try check(page.item.bounds)
        let detail = max(across, down)
        return Sheet(
            size: page.size, area: area,
            inkScale: min(detail * inkDetail, Exporter.pixelLimit / max(area.width, area.height)), unit: detail
        ) { context in
            context.scaleBy(x: across, y: down)
            context.translateBy(x: -frame.x, y: -frame.y)
            // Upright, however the page is turned on the board.
            var upright = page.item
            upright.rotation = -page.item.rotation
            BoardRenderer.turn(context, for: upright)
        }
    }

    /// A page of a PDF on the board and the size it is written at.
    private struct Page {
        let item: Item
        let page: Int
        let file: Int
        let size: CGSize
    }

    private static func pages(of board: Board, images: Artwork) -> [Page] {
        var files: [String: Int] = [:]
        return board.visibleItems.compactMap { item -> Page? in
            guard case .picture(let picture) = item.content, item.frame.width > 0, item.frame.height > 0,
                let size = images.pdf(picture.asset)?.size(ofPage: picture.page ?? 1)
            else { return nil }
            let file = files[picture.asset] ?? files.count
            files[picture.asset] = file
            let crop = picture.pageCrop
            return Page(
                item: item, page: picture.page ?? 1, file: file,
                size: CGSize(width: size.width * crop.width, height: size.height * crop.height))
        }
        .enumerated()
        .sorted { ($0.element.file, $0.element.page, $0.offset) < ($1.element.file, $1.element.page, $1.offset) }
        .map(\.element)
    }
}
