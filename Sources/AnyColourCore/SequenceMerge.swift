import Foundation

/// Puts together what the builder makes and what somebody has done by hand.
enum SequenceMerge {
    /// Less than this is no more than rounding.
    private static let slack = 0.5

    // MARK: Places

    /// What the builder made, where it put it on the board.
    static func put(_ piece: SequencePiece, _ part: SequencePart?, _ corner: Point) -> Item {
        var item = Item(content: piece.content)
        // A later version may set things out in another way, so what counts is where this was put then.
        if let part { item.frame = part.place }
        item.frame = item.frame.offsetBy(corner)
        return item
    }

    static func isMoved(_ item: Item, _ piece: SequencePiece, _ corner: Point) -> Bool {
        let old = put(piece, item.meta.part, corner)
        if case .connector(let line) = item.content, case .connector(let was) = old.content {
            // A line that holds on to something goes along with it.
            let hasMovedStart = line.start.item == nil && isApart(line.start.point, was.start.point)
            return hasMovedStart || isApart(line.end.point, was.end.point)
        }
        let (a, b) = (item.frame, old.frame)
        return isApart(Point(x: a.x, y: a.y), Point(x: b.x, y: b.y)) || abs(a.width - b.width) > slack
            || abs(a.height - b.height) > slack || item.rotation != 0
    }

    private static func isApart(_ a: Point, _ b: Point) -> Bool { a.distance(to: b) > slack }

    /// `new` as far from its place as `now` is from where it was.
    private static func shifted(_ new: Point, _ now: Point, from old: Point) -> Point { new + (now - old) }

    /// `new` as far from its place as `now` is from where it was put.
    static func moved(_ new: Item, _ now: Item, from old: Item) -> Item {
        var result = new
        if case .connector(var line) = new.content, case .connector(let here) = now.content,
            case .connector(let was) = old.content
        {
            line.start.point = shifted(line.start.point, here.start.point, from: was.start.point)
            line.end.point = shifted(line.end.point, here.end.point, from: was.end.point)
            result.content = .connector(line)
            return result
        }
        let (a, b, c) = (new.frame, now.frame, old.frame)
        result.frame = Rect(
            x: a.x + b.x - c.x, y: a.y + b.y - c.y, width: max(1, a.width + b.width - c.width),
            height: max(1, a.height + b.height - c.height))
        return result
    }

    // MARK: Looks

    static func isRestyled(_ now: Item.Content, from old: Item.Content) -> Bool {
        switch (now, old) {
        case (.shape(var a), .shape(let b)):
            (a.frame, a.text, a.sequence) = (b.frame, b.text, b.sequence)
            return a != b
        case (.connector(var a), .connector(let b)):
            (a.start.point, a.start.item, a.end.point, a.end.item, a.label) = (
                b.start.point, b.start.item, b.end.point, b.end.item, b.label
            )
            return a != b
        default: return true
        }
    }

    /// `now` with the words and the sense of `new`. Its looks change too, but not those that were chosen by hand.
    static func merged(_ new: Item.Content, _ now: Item.Content, from old: Item.Content) -> Item.Content {
        func look<T: Equatable>(_ new: T, _ now: T, _ old: T) -> T { now == old ? new : now }
        // What says something, such as a dashed line for a reply, is changed in the builder last.
        func sense<T: Equatable>(_ new: T, _ now: T, _ old: T) -> T { new != old ? new : now }
        switch (new, now, old) {
        case (.shape(let new), .shape(var now), .shape(let old)):
            // First, so that formatted words keep their looks where they are the same.
            if now.text != new.text { now.text = new.text }
            now.textStyle = look(new.textStyle, now.textStyle, old.textStyle)
            now.fill = look(new.fill, now.fill, old.fill)
            now.stroke = look(new.stroke, now.stroke, old.stroke)
            now.lineWidth = look(new.lineWidth, now.lineWidth, old.lineWidth)
            now.frame = new.frame
            return .shape(now)
        case (.connector(let new), .connector(var now), .connector(let old)):
            (now.start.point, now.end.point) = (new.start.point, new.end.point)
            now.start.arrow = sense(new.start.arrow, now.start.arrow, old.start.arrow)
            now.end.arrow = sense(new.end.arrow, now.end.arrow, old.end.arrow)
            now.tip = sense(new.tip, now.tip, old.tip)
            now.dash = sense(new.dash, now.dash, old.dash)
            now.loop = sense(new.loop, now.loop, old.loop)
            now.color = look(new.color, now.color, old.color)
            now.lineWidth = look(new.lineWidth, now.lineWidth, old.lineWidth)
            now.labelBeside = look(new.labelBeside, now.labelBeside, old.labelBeside)
            now.label = new.label
            return .connector(now)
        default: return now
        }
    }
}
