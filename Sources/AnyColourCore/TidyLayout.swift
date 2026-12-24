import Foundation

/// Works out where boxes go when they are tidied. Tidying what is already tidy moves nothing.
enum TidyLayout {
    /// The spacing of the canvas pattern.
    static let gap = 20.0

    /// The room an item is given: its `bounds`, and for a frame also its title.
    static func room(for item: Item, _ bounds: Rect) -> Rect {
        guard item.isContainer else { return bounds }
        return Rect(
            x: bounds.x, y: bounds.y - FrameTitle.room, width: bounds.width, height: bounds.height + FrameTitle.room)
    }

    /// Boxes, by index, in rows from top to bottom and from left to right in each.
    static func readingRows(_ boxes: [Rect]) -> [[Int]] {
        var rows: [Band] = []
        for i in boxes.indices.sorted(by: { (boxes[$0].minY, $0) < (boxes[$1].minY, $1) }) {
            if let row = rows.last, row.isLevel(with: boxes[i]) {
                rows[rows.count - 1].add(i, boxes[i])
            } else {
                rows.append(Band(i, boxes[i]))
            }
        }
        return rows.map { row in
            row.members.sorted { (boxes[$0].minX, boxes[$0].minY, $0) < (boxes[$1].minX, boxes[$1].minY, $1) }
        }
    }

    /// A row as it is being found: where its members begin and end on average, so that one that is out of line
    /// does not draw the next row into it.
    private struct Band {
        var members: [Int]
        private var tops: Double
        private var bottoms: Double

        init(_ index: Int, _ box: Rect) {
            (members, tops, bottoms) = ([index], box.minY, box.maxY)
        }

        mutating func add(_ index: Int, _ box: Rect) {
            members.append(index)
            tops += box.minY
            bottoms += box.maxY
        }

        /// Whether the middle of either is beside the other.
        func isLevel(with box: Rect) -> Bool {
            let (top, bottom) = (tops / Double(members.count), bottoms / Double(members.count))
            return (top..<max(top, bottom)).contains(box.midY)
                || (box.minY..<max(box.minY, box.maxY)).contains((top + bottom) / 2)
        }
    }

    /// The top left corners of the boxes set out in a grid from `corner`, in the order they are read in now.
    /// One row stays one row and one column a column. Rows step over the obstacles.
    static func grid(_ boxes: [Rect], from corner: Point, around obstacles: [Rect]) -> [Point] {
        grid(boxes, in: readingRows(boxes).flatMap(\.self), from: corner, around: obstacles)
    }

    /// The same with the boxes put in the order given.
    static func grid(_ boxes: [Rect], in order: [Int], from corner: Point, around obstacles: [Rect]) -> [Point] {
        let count = columnCount(boxes, rows: readingRows(boxes))
        let widths = (0..<count).map { column in
            stride(from: column, to: order.count, by: count).map { boxes[order[$0]].width }.max() ?? 0
        }
        var corners = boxes.map { Point(x: $0.x, y: $0.y) }
        var y = corner.y
        for start in stride(from: 0, to: order.count, by: count) {
            let row = order[start..<min(start + count, order.count)]
            let width = widths.prefix(row.count).reduce(0, +) + gap * Double(row.count - 1)
            let height = row.map { boxes[$0].height }.max() ?? 0
            y = clear(Rect(x: corner.x, y: y, width: width, height: height), of: obstacles)
            var x = corner.x
            for (i, room) in zip(row, widths) {
                corners[i] = Point(x: x, y: y)
                x += room + gap
            }
            y += height + gap
        }
        return corners
    }

    private static func columnCount(_ boxes: [Rect], rows: [[Int]]) -> Int {
        // Turning the board on its side makes columns of its rows.
        let isColumn = readingRows(boxes.map { Rect(x: $0.y, y: $0.x, width: $0.height, height: $0.width) }).count == 1
        if rows.count > 1, isColumn { return 1 }
        let widest = rows.map(\.count).max() ?? 1
        // Scattered down a slope, or piled up in one place.
        if widest == 1 || (rows.count == 1 && isColumn) { return Int(Double(boxes.count).squareRoot().rounded(.up)) }
        return widest
    }

    /// The top left corners of the boxes stacked in one column for each group, from `corner`.
    static func columns(_ groups: [[Rect]], from corner: Point, around obstacles: [Rect]) -> [[Point]] {
        var x = corner.x
        return groups.map { boxes in
            defer { x += (boxes.map(\.width).max() ?? 0) + gap }
            var y = corner.y
            return boxes.map { box in
                let top = clear(Rect(x: x, y: y, width: box.width, height: box.height), of: obstacles)
                y = top + box.height + gap
                return Point(x: x, y: top)
            }
        }
    }

    /// The nearest place for the top of `box`, going down, where it keeps its distance from every obstacle.
    private static func clear(_ box: Rect, of obstacles: [Rect]) -> Double {
        var spot = box
        // Top to bottom, so moving below one obstacle never lands on an earlier one.
        for other in obstacles.sorted(by: { $0.minY < $1.minY }) where spot.insetBy(-gap / 2).intersects(other) {
            spot.y = other.maxY + gap
        }
        return spot.y
    }
}
