import Foundation

/// The offer to put something at the loose end of a line just drawn from an item.
public struct ConnectedItemOffer: Equatable, Identifiable, Sendable {
    /// The line.
    public let id: UUID
    /// The item the line was drawn from.
    public let source: UUID
}

/// What can be put there.
public enum ConnectedItem: Hashable, Sendable {
    case shape(Shape.Kind)
    case sticky
    case text

    /// What is offered, in order.
    public static let common: [Self] =
        [.rectangle, .roundedRectangle, .ellipse, .diamond, .triangle, .parallelogram].map(Self.shape)
        + [.sticky, .text]
}

public extension CanvasController {
    /// Where the line on offer ends, in board coordinates. `nil` once the line is gone or attached.
    var connectedItemPoint: Point? { offeredLine?.line.end.point }

    /// Turns the offer down. The line stays as it is.
    func dismissConnectedItem() { connectedItemOffer = nil }

    /// Puts `choice` at the end of the line on offer, looking like the item at the other end and ready for typing.
    /// The line and the new item are one undo step.
    @discardableResult
    func addConnectedItem(_ choice: ConnectedItem) -> UUID? {
        defer { connectedItemOffer = nil }
        guard let (lineItem, line) = offeredLine, let offer = connectedItemOffer else { return nil }
        let frame = frame(of: choice, from: line.start.point, to: line.end.point)
        var content = content(of: choice, in: frame)
        var meta = ItemMeta(layer: lineItem.meta.layer)
        if let source = editor.item(offer.source) {
            content = Editor.matching(content, to: source.content)
            meta.opacity = source.meta.opacity
        }
        let item = Item(content: content, meta: meta)
        editor.extendInsertion(of: lineItem.id) { board in
            guard let i = board.items.firstIndex(where: { $0.id == lineItem.id }) else { return }
            var joined = line
            joined.end.item = item.id
            board.items[i].content = .connector(joined)
            board.items.append(item)
        }
        editor.selection = [item.id]
        editingItem = item.id
        return item.id
    }

    private var offeredLine: (item: Item, line: Connector)? {
        guard let item = connectedItemOffer.flatMap({ editor.item($0.id) }), editor.board.isEditable(item),
            case .connector(let line) = item.content, line.end.item == nil
        else { return nil }
        return (item, line)
    }

    private func content(of choice: ConnectedItem, in frame: Rect) -> Item.Content {
        switch choice {
        case .shape(let kind): .shape(styles.shape(kind, frame: frame))
        case .sticky: .sticky(styles.sticky(frame: frame))
        case .text: .text(styles.text(frame: frame))
        }
    }

    /// The middle of the nearest side sits where the line was let go.
    private func frame(of choice: ConnectedItem, from start: Point, to end: Point) -> Rect {
        let size =
            switch choice {
            case .shape: Self.shapeSize
            case .sticky: Self.stickySize
            case .text: textFrame(at: end)
            }
        let way = end - start
        var corner = Point(x: end.x - size.width / 2, y: end.y - size.height / 2)
        if abs(way.x) >= abs(way.y) {
            corner.x = way.x < 0 ? end.x - size.width : end.x
        } else {
            corner.y = way.y < 0 ? end.y - size.height : end.y
        }
        corner = snapped(corner)
        return Rect(x: corner.x, y: corner.y, width: size.width, height: size.height)
    }
}
