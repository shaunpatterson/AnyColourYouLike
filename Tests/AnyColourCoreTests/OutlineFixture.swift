import Foundation

@testable import AnyColourCore

/// The same numbers on every run.
struct Dice: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: Int) { state = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum OutlineBoards {
    /// A board as a stranger's file may describe it: frames in frames and in themselves, groups across frames, items
    /// in cells of tables that are not there, and lines to nothing, to each other and round in circles.
    static func wild(_ dice: inout Dice) -> Board {
        let ids = (0..<Int.random(in: 1...40, using: &dice)).map { _ in UUID() }
        let groups = [UUID(), UUID(), UUID()]
        let hidden = Layer(name: "Hidden", hidden: true)
        let items = ids.map { id in
            var item = Item(id: id, content: content(ids, &dice))
            if Int.random(in: 0..<3, using: &dice) == 0 { item.group = groups.randomElement(using: &dice) }
            if Bool.random(using: &dice) { item.meta.container = target(ids, &dice) }
            if Int.random(in: 0..<5, using: &dice) == 0 {
                item.meta.cell = CellAnchor(
                    table: target(ids, &dice), row: Int.random(in: 0..<3, using: &dice), column: 0)
            }
            if Int.random(in: 0..<10, using: &dice) == 0 { item.meta.layer = hidden.id }
            return item
        }
        return Board(title: "Wild", items: items, layers: [hidden])
    }

    /// Now and then something that is not on the board.
    private static func target(_ ids: [UUID], _ dice: inout Dice) -> UUID {
        Int.random(in: 0..<8, using: &dice) == 0 ? UUID() : ids.randomElement(using: &dice) ?? UUID()
    }

    private static func content(_ ids: [UUID], _ dice: inout Dice) -> Item.Content {
        func side() -> Double { Double(Int.random(in: 0...30, using: &dice) * 10) }
        let box = tableBox(3 * side(), 3 * side(), side(), side())
        switch Int.random(in: 0..<8, using: &dice) {
        case 0, 1:
            guard case .shape(var shape) = strangeFrame(UUID(), box, in: nil).content else { return .ink([]) }
            shape.text = "Frame"
            return .shape(shape)
        case 2: return .table(Table(frame: box, rows: 3, columns: 1))
        case 3: return .ink([pen([Point(x: box.x, y: box.y), Point(x: box.maxX, y: box.maxY)])])
        case 4, 5:
            func end() -> Connector.End {
                .init(
                    item: Bool.random(using: &dice) ? target(ids, &dice) : nil, point: Point(x: side(), y: side()),
                    arrow: Bool.random(using: &dice))
            }
            return .connector(Connector(start: end(), end: end()))
        default: return .sticky(Sticky(frame: box, text: "Note"))
        }
    }

    /// Notes, groups and lines in frames, laid out the way people leave them, with some items locked.
    static func lived(_ dice: inout Dice) -> Editor {
        let editor = Editor(board: Board(title: "Lived"))
        var notes: [UUID] = []
        for column in 0..<3 {
            let corner = Point(x: Double(column) * 700, y: Double(Int.random(in: 0...80, using: &dice)))
            for _ in 0..<Int.random(in: 2...5, using: &dice) {
                let size = Double(Int.random(in: 4...12, using: &dice) * 10)
                let box = tableBox(
                    corner.x + Double(Int.random(in: 20...380, using: &dice)),
                    corner.y + Double(Int.random(in: 20...280, using: &dice)), size, size)
                notes.append(editor.insert(.sticky(Sticky(frame: box, text: "\(notes.count)"))))
            }
            editor.addFrame(Rect(x: corner.x, y: corner.y, width: 500, height: 400))
        }
        for _ in 0..<4 {
            guard let a = notes.randomElement(using: &dice), let b = notes.randomElement(using: &dice) else { break }
            editor.insert(.connector(Connector(start: .init(item: a, point: .zero), end: .init(item: b, point: .zero))))
        }
        editor.selection = Set(notes.prefix(2))
        editor.group()
        if let locked = notes.last, Bool.random(using: &dice) {
            editor.selection = [locked]
            editor.setLocked(true)
        }
        editor.selection = []
        return editor
    }
}

extension BoardOutline {
    /// The rows as an indented list, for tests to read.
    var drawn: [String] {
        rows.map { row in String(repeating: "  ", count: row.depth) + name(of: row.id) }
    }
}

extension Editor {
    @discardableResult
    func note(_ text: String, _ x: Double, _ y: Double) -> UUID {
        insert(.sticky(Sticky(frame: tableBox(x, y, 50, 50), text: text)))
    }

    @discardableResult
    func arrow(_ a: UUID?, _ b: UUID?) -> UUID {
        insert(
            .connector(
                Connector(
                    start: .init(item: a, point: .zero), end: .init(item: b, point: Point(x: 9, y: 9), arrow: true))))
    }
}
