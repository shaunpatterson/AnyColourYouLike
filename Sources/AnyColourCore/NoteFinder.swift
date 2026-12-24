import Foundation

/// Tells which sticky note a drawing belongs on, from where it lies.
struct NoteFinder {
    /// How much of a stroke's length has to be on the note it starts on.
    private static let share = 4.0 / 5
    /// How much of its writing a note keeps hold of when the writing is moved.
    private static let hold = 1.0 / 2
    private static let slack = 1e-9

    private let board: Board
    /// Where the ones on show are, back to front.
    private let notes: [(place: Int, bounds: Rect)]

    init(_ board: Board) { self.init(board) { _ in true } }

    /// Only with the notes, by their place on the board, that `counts` says can be written on.
    init(_ board: Board, where counts: (Int) -> Bool) {
        self.board = board
        notes = board.items.indices
            .filter { board.items[$0].isNote && board.isVisible(board.items[$0]) && counts($0) }
            .map { ($0, board.items[$0].bounds) }
    }

    /// The note that takes what is written at `p`: the one in front, unless something else lies over it there.
    private func note(at p: Point) -> Item? {
        let top = notes.last { $0.bounds.contains(p) && board.items[$0.place].isHit(at: p, tolerance: 0) }
        guard let top else { return nil }
        let isCovered = board.items[(top.place + 1)...].contains { item in
            item.hidesNotes && board.isVisible(item) && item.isHit(at: p, tolerance: 0)
        }
        return isCovered ? nil : board.items[top.place]
    }

    /// The note that a stroke belongs on when it has just been drawn.
    func note(for stroke: Stroke) -> Item? {
        let line = stroke.boardPoints
        guard let start = line.first, let note = note(at: start),
            Self.share(of: [line], on: note) >= Self.share - Self.slack
        else { return nil }
        return note
    }

    /// The note that a drawing belongs on when it has been put where it is: one that it lies on altogether, or else the
    /// one it was on, `own`, unless most of it is somewhere else now.
    func home(of drawing: Item, on own: Item?) -> Item? {
        guard drawing.canBeOnNote, case .ink(let strokes) = drawing.content else { return nil }
        if notes.isEmpty, own == nil { return nil }
        let lines = strokes.map(\.boardPoints)
        guard let start = lines.first?.first else { return nil }
        if let note = note(at: start),
            lines.allSatisfy({ $0.allSatisfy { note.isHit(at: $0, tolerance: Self.slack) } })
        {
            return note
        }
        return own.flatMap { Self.share(of: lines, on: $0) >= Self.hold ? $0 : nil }
    }

    /// The share of the length of some lines that is on a note. Dots have no length, so they count by their number.
    private static func share(of lines: [[Point]], on note: Item) -> Double {
        let (frame, turn) = (note.frame, note.rotation)
        let local = turn == 0 ? lines : lines.map { $0.map { $0.rotated(by: -turn, around: frame.center) } }
        let length = local.reduce(0) { $0 + $1.pathLength }
        guard length > 0 else {
            let points = local.joined()
            return Double(points.count(where: frame.contains)) / Double(max(1, points.count))
        }
        let inside = local.reduce(0) { sum, line in
            zip(line, line.dropFirst()).reduce(sum) { $0 + frame.length(of: $1.0, $1.1) }
        }
        return inside / length
    }
}

private extension Item {
    /// Whether what is under it cannot be written on. Lines, drawings and frames do not get in the way.
    var hidesNotes: Bool {
        switch content {
        case .ink, .connector: false
        case .shape(let shape): shape.container != true && shape.fill != nil
        case .sticky, .text, .picture, .table, .link, .file, .board: true
        }
    }
}

private extension Rect {
    /// How much of a straight line is inside.
    func length(of a: Point, _ b: Point) -> Double {
        let way = b - a
        var (start, end) = (0.0, 1.0)
        for (from, by, low, high) in [(a.x, way.x, minX, maxX), (a.y, way.y, minY, maxY)] {
            if by == 0 {
                if from < low || from > high { return 0 }
                continue
            }
            let (first, second) = ((low - from) / by, (high - from) / by)
            (start, end) = (max(start, min(first, second)), min(end, max(first, second)))
        }
        return end > start ? (end - start) * a.distance(to: b) : 0
    }
}
