import Foundation

public extension Editor {
    // MARK: Item styling

    func setOpacity(_ opacity: Double) {
        let value = min(1, max(0.1, opacity))
        updateSelected { $0.meta.opacity = value >= 1 ? nil : value }
    }

    func setShapeStyle(_ body: (inout Shape) -> Void) {
        updateSelected { item in
            guard case .shape(var shape) = item.content else { return }
            body(&shape)
            item.content = .shape(shape)
        }
    }

    func setLineStyle(_ body: (inout Connector) -> Void) {
        updateSelected { item in
            guard case .connector(var line) = item.content else { return }
            body(&line)
            item.content = .connector(line)
        }
    }

    func setPicture(_ body: (inout Picture) -> Void) {
        updateSelected { item in
            guard case .picture(var picture) = item.content else { return }
            body(&picture)
            item.content = .picture(picture)
        }
    }

    /// Shows only `crop` (unit coordinates of the source), resizing the frame so nothing is stretched.
    func crop(_ id: UUID, to crop: Rect) {
        let x = min(0.95, max(0, crop.x))
        let y = min(0.95, max(0, crop.y))
        let next = Rect(
            x: x, y: y, width: min(1 - x, max(0.05, crop.width)), height: min(1 - y, max(0.05, crop.height)))
        update(id) { content in
            guard case .picture(var picture) = content else { return }
            picture.frame.width *= next.width / picture.crop.width
            picture.frame.height *= next.height / picture.crop.height
            picture.crop = next
            content = .picture(picture)
        }
    }

    // MARK: Flip and order

    /// Mirrors the selection about its own centre line.
    func flip(_ axis: Axis) {
        guard let box = selectionFrame else { return }
        let horizontal = axis == .horizontal
        func mirror(_ p: Point) -> Point {
            horizontal ? Point(x: 2 * box.midX - p.x, y: p.y) : Point(x: p.x, y: 2 * box.midY - p.y)
        }
        updateSelected { item in
            switch item.content {
            case .ink(var strokes):
                for i in strokes.indices { strokes[i].mirror(axis, about: box.center) }
                item.content = .ink(strokes)
            case .connector(var line):
                line.start.point = mirror(line.start.point)
                line.end.point = mirror(line.end.point)
                item.content = .connector(line)
            default:
                let centre = item.frame.center
                item.frame = item.frame.offsetBy(mirror(centre) - centre)
                item.rotation = -item.rotation
                item.content = item.content.mirrored(axis)
            }
        }
    }

    /// Moves the selection one step towards the front.
    func bringForward() {
        let moving = selectionWithContents
        change { board in
            for i in board.items.indices.reversed().dropFirst()
            where moving.contains(board.items[i].id) && !moving.contains(board.items[i + 1].id) {
                board.items.swapAt(i, i + 1)
            }
        }
    }

    /// Moves the selection one step towards the back.
    func sendBackward() {
        let moving = selectionWithContents
        change { board in
            for i in board.items.indices.dropFirst()
            where moving.contains(board.items[i].id) && !moving.contains(board.items[i - 1].id) {
                board.items.swapAt(i, i - 1)
            }
        }
    }

    // MARK: Notes on items

    func vote(_ delta: Int) {
        updateSelected { item in
            let votes = max(0, (item.meta.votes ?? 0) + delta)
            item.meta.votes = votes == 0 ? nil : votes
        }
    }

    func clearVotes() {
        change { board in
            for i in board.items.indices { board.items[i].meta.votes = nil }
        }
    }

    func setComment(_ text: String, of id: UUID) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        change { board in
            guard let i = board.items.firstIndex(where: { $0.id == id }) else { return }
            board.items[i].meta.comment = trimmed.isEmpty ? nil : trimmed
        }
    }

    /// Attaches a web address to the selection. An empty string removes it; returns `false` if it is not one.
    @discardableResult
    func setLink(_ address: String) -> Bool {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        var link: String?
        if !trimmed.isEmpty {
            guard let url = WebAddress.url(trimmed) else { return false }
            link = url.absoluteString
        }
        updateSelected { $0.meta.link = link }
        return true
    }

    // MARK: Find

    /// Visible items whose text or comment contains `query`, front to back.
    func find(_ query: String) -> [Item] {
        guard !query.isEmpty else { return [] }
        return board.visibleItems.reversed().filter { item in
            item.text.localizedCaseInsensitiveContains(query)
                || (item.meta.comment?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }
}

public enum WebAddress {
    /// An `http` or `https` address, adding the scheme when it was left off. Nothing else may be opened from a board.
    public static func url(_ address: String) -> URL? {
        guard let url = URL(string: address.contains("://") ? address : "https://\(address)"),
            ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host()?.contains(".") == true
        else { return nil }
        return url
    }
}

extension Item.Content {
    /// The same content reflected in place; text is never mirrored.
    func mirrored(_ axis: Editor.Axis) -> Self {
        switch self {
        case .shape(var shape):
            if axis == .horizontal {
                shape.flipHorizontal = shape.flipHorizontal == true ? nil : true
            } else {
                shape.flipVertical = shape.flipVertical == true ? nil : true
            }
            return .shape(shape)
        case .picture(var picture):
            if axis == .horizontal {
                picture.flipHorizontal = picture.flipHorizontal == true ? nil : true
            } else {
                picture.flipVertical = picture.flipVertical == true ? nil : true
            }
            return .picture(picture)
        default: return self
        }
    }
}

extension Stroke {
    mutating func mirror(_ axis: Editor.Axis, about centre: Point) {
        let t = transform
        if axis == .horizontal {
            transform = Transform(a: -t.a, b: t.b, c: -t.c, d: t.d, tx: 2 * centre.x - t.tx, ty: t.ty)
        } else {
            transform = Transform(a: t.a, b: -t.b, c: t.c, d: -t.d, tx: t.tx, ty: 2 * centre.y - t.ty)
        }
    }
}
