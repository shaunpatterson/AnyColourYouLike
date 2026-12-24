import AnyColourCore
import CoreGraphics

extension BoardRenderer {
    /// Marks a picture as one that plays.
    func drawPlayBadge(on frame: Rect, in context: CGContext) {
        let radius = min(28, min(frame.width, frame.height) / 4)
        let (x, y) = (frame.midX, frame.midY)
        context.setFillColor(CGColor(gray: 0, alpha: 0.55))
        context.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.addLines(between: [
            CGPoint(x: x - radius * 0.3, y: y - radius * 0.45), CGPoint(x: x + radius * 0.5, y: y),
            CGPoint(x: x - radius * 0.3, y: y + radius * 0.45),
        ])
        context.fillPath()
    }
}

public extension BoardRenderer {
    /// Draws only what is stacked above `item`, on nothing, to go over a video playing on the item's card.
    @MainActor
    func draw(_ board: Board, inFrontOf item: Item, visible: Rect, in context: CGContext) {
        var front = board
        front.items = board.items(inFrontOf: item.id)
        if dark, board.background == .white { front.items = front.items.map(Self.adapted) }
        front.background = RGBA(r: 0, g: 0, b: 0, a: 0)
        front.showsGrid = false
        drawBadges(item, in: context)
        draw(front, visible: visible, in: context)
    }
}
