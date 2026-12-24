import Foundation

public extension Board {
    /// Whether the card `id` may be playing: it is on the board and in sight, and on the scene being presented, if any.
    func canPlay(_ id: UUID, presenting scene: Int? = nil) -> Bool {
        guard let item = itemInSight(id, presenting: scene), case .file = item.content else { return false }
        return true
    }

    internal func itemInSight(_ id: UUID, presenting scene: Int?) -> Item? {
        guard let item = visibleItems.first(where: { $0.id == id }) else { return nil }
        guard let scene, scenes.indices.contains(scene) else { return item }
        return item.bounds.overlap(with: scenes[scene].rect) > 0 ? item : nil
    }

    /// Visible items stacked above `id`, back to front.
    func items(inFrontOf id: UUID) -> [Item] {
        let visible = visibleItems
        guard let index = visible.firstIndex(where: { $0.id == id }) else { return [] }
        return Array(visible[(index + 1)...])
    }
}

public extension Rect {
    /// The area the two rectangles share; nothing when they only touch.
    func overlap(with other: Self) -> Double {
        max(0, min(maxX, other.maxX) - max(minX, other.minX)) * max(0, min(maxY, other.maxY) - max(minY, other.minY))
    }
}

/// Where a card that is playing appears on screen, in view points, and where its controls go.
public struct MediaPlacement: Equatable, Sendable {
    /// Sizes the controls can take.
    public struct Controls: Equatable, Sendable {
        public var minimumWidth, maximumWidth, height: Double
        /// Whether they may hide the card. A voice note's has nothing to watch, and is hardly taller than they are.
        public var coverCard: Bool

        public init(minimumWidth: Double, maximumWidth: Double, height: Double, coverCard: Bool) {
            (self.minimumWidth, self.maximumWidth, self.height) = (minimumWidth, maximumWidth, height)
            self.coverCard = coverCard
        }
    }

    static let margin = 8.0

    /// The card before it is turned about its middle.
    public let card: Rect
    /// Radians clockwise.
    public let rotation: Double
    private let canvas: Rect
    /// Boxes around the items in front of the card.
    private let covers: [Rect]

    /// `front` is what is stacked above the card. The canvas size matters only to the controls.
    public init(of item: Item, in front: [Item] = [], viewport: Viewport, width: Double = 0, height: Double = 0) {
        func onScreen(_ rect: Rect) -> Rect {
            Rect(viewport.toView(Point(x: rect.minX, y: rect.minY)), viewport.toView(Point(x: rect.maxX, y: rect.maxY)))
        }
        card = onScreen(item.frame)
        rotation = item.rotation
        canvas = Rect(x: 0, y: 0, width: width, height: height)
        covers = front.map { onScreen($0.bounds) }
    }

    /// The corners of the turned card, clockwise from its top left.
    public var corners: [Point] {
        [Handle.topLeft, .topRight, .bottomRight, .bottomLeft]
            .map { $0.point(in: card).rotated(by: rotation, around: card.center) }
    }

    /// An upright box for the controls: on the card when they fit, else beside it, and always on screen.
    /// It keeps off the items in front of the card, so those can still be picked. `nil` when the card is out of sight.
    public func controls(_ size: Controls) -> Rect? {
        let box = card.rotated(by: rotation)
        guard box.overlap(with: canvas) > 0 else { return nil }
        let cross = visibleCross
        let room = cross.width - 2 * Self.margin
        let width = min(max(room, size.minimumWidth), size.maximumWidth, canvas.width)
        func bar(top: Double) -> Rect {
            Rect(
                x: clamp(cross.midX - width / 2, to: canvas.width - width),
                y: clamp(top, to: canvas.height - size.height), width: width, height: size.height)
        }
        let outside = [box.maxY + Self.margin, box.minY - Self.margin - size.height]
        let foot = cross.maxY - Self.margin - size.height
        let inside: [Double] =
            if size.coverCard {
                [cross.midY - size.height / 2]
            } else if room >= size.minimumWidth, cross.height >= 2 * size.height {
                [foot, cross.minY + Self.margin]
            } else {
                []
            }
        let places = (inside + outside + [foot]).map(bar)
        func covered(_ place: Rect) -> Double { covers.reduce(0) { $0 + $1.overlap(with: place) } }
        // The first of the least covered.
        return places.min { covered($0) < covered($1) }
    }

    /// How far the card reaches across and down through its middle, as far as that is on screen.
    private var visibleCross: Rect {
        let (cosine, sine) = (abs(cos(rotation)), abs(sin(rotation)))
        // Through the middle, a turned card ends at whichever pair of sides comes first.
        let width = min(card.width / max(cosine, .ulpOfOne), card.height / max(sine, .ulpOfOne))
        let height = min(card.height / max(cosine, .ulpOfOne), card.width / max(sine, .ulpOfOne))
        let centre = card.center
        return Rect(
            Point(x: clamp(centre.x - width / 2, to: canvas.width), y: clamp(centre.y - height / 2, to: canvas.height)),
            Point(x: clamp(centre.x + width / 2, to: canvas.width), y: clamp(centre.y + height / 2, to: canvas.height)))
    }

    private func clamp(_ value: Double, to limit: Double) -> Double { max(0, min(limit, value)) }
}
