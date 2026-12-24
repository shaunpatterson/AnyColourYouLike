import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Small pictures of boards, for the library.
extension AppModel {
    /// A board with more items than this keeps its old picture while it is open.
    private static let liveThumbnailLimit = 500

    func isOpen(_ id: UUID) -> Bool { openID == id }

    /// Drawing thousands of items after every save would hold up whoever is making the changes.
    private func isLargeAndOpen(_ id: UUID) -> Bool {
        isOpen(id) && (editor?.board.items.count ?? 0) > Self.liveThumbnailLimit
    }

    /// A picture of everything on the board, or `nil` when it is empty.
    public func thumbnail(for info: BoardInfo) async -> CGImage? {
        // A locked board shows nothing of itself.
        if info.locked == true { return nil }
        if let cached = thumbnails[info.id], cached.modified == info.modified || isLargeAndOpen(info.id) {
            return cached.image
        }
        var image: CGImage?
        if let board = try? await library.open(info.id) {
            let pictures = await pictures(for: board, in: await library.store(for: info.id))
            do { image = Exporter.decode(try Exporter.png(board, images: pictures, longestSide: 320)) } catch {
                // Whoever asks next may get one with all of the ink.
                if error as? Exporter.Failure == .missingInk { return nil }
            }
        }
        // It may have been locked while it was being drawn.
        if await library.info(info.id)?.locked == true { return nil }
        thumbnails[info.id] = (info.modified, image)
        return image
    }
}
