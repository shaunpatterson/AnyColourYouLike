import Foundation

/// Where a web page shown on its card goes on screen, in view points: a bar of controls with the page below it.
///
/// The page stays upright on a turned card.
public struct WebPlacement: Equatable, Sendable {
    /// Sizes the bar can take.
    public struct Bar: Equatable, Sendable {
        public var minimumWidth, height: Double

        public init(minimumWidth: Double, height: Double) {
            (self.minimumWidth, self.height) = (minimumWidth, height)
        }
    }

    /// Anything smaller could not be used, and anything larger would take too much memory: the card shows instead.
    static let usable = 120.0...4_096.0

    /// `nil` while the page would be too small or too large.
    public let page: Rect?
    /// Kept on screen while any of the card is in sight, else `nil`.
    public let bar: Rect?
    /// Magnifies what is on the page as much as the board, so that zooming does not lay it out again.
    public let magnification: Double

    public init(of item: Item, viewport: Viewport, bar size: Bar, width: Double, height: Double) {
        let card = MediaPlacement(of: item, viewport: viewport).card
        let below = Rect(x: card.x, y: card.y + size.height, width: card.width, height: card.height - size.height)
        page = Self.usable.contains(below.width) && Self.usable.contains(below.height) ? below : nil
        magnification = viewport.zoom
        guard card.overlap(with: Rect(x: 0, y: 0, width: width, height: height)) > 0 else {
            bar = nil
            return
        }
        let barWidth = min(max(card.width, size.minimumWidth), width)
        bar = Rect(
            x: min(max(0, card.midX - barWidth / 2), width - barWidth),
            y: min(max(0, card.y), max(0, height - size.height)), width: barWidth, height: size.height)
    }
}

public extension Board {
    /// Whether the card `id` may be showing `address`: it is a link to there and in sight, as in `canPlay`.
    func canShowPage(_ address: String, on id: UUID, presenting scene: Int? = nil) -> Bool {
        guard let item = itemInSight(id, presenting: scene), case .link(let card) = item.content else { return false }
        return card.url == address
    }
}

public extension Editor {
    /// The smallest card a web page can be read on.
    internal static let pageWidth = 480.0
    internal static let pageHeight = 360.0

    /// Enlarges a link card that is too small to show its web page on.
    func makeRoomForPage(on id: UUID) {
        guard let card = item(id), board.isEditable(card), card.meta.cell == nil, case .link(var link) = card.content,
            link.frame.width < Self.pageWidth || link.frame.height < Self.pageHeight
        else { return }
        link.frame.width = max(link.frame.width, Self.pageWidth)
        link.frame.height = max(link.frame.height, Self.pageHeight)
        update(id) { $0 = .link(link) }
    }
}

public extension CanvasController {
    /// Whether a touch at `view` is for the web page on the card `id`, rather than for the board: nothing on the
    /// board is over it there, and the tool chosen would only have picked the card.
    func isForPage(_ view: Point, on id: UUID, presenting: Bool) -> Bool {
        guard presenting || tool == .select, !isOnHandle(view), !isOnGeometry(view) else { return false }
        return editor.hit(viewport.toBoard(view), tolerance: 0)?.id == id
    }
}
