import Foundation

/// Sets out a sequence diagram from the top down, with the corner of its frame at the origin.
struct SequenceMaker {
    typealias Size = SequenceSize

    struct Bar {
        var step: Int
        var from: Double
    }

    struct OpenBlock {
        var block: SequenceDiagram.Block
        var step: Int
        var top: Double
        /// What is in it, from side to side.
        var left = Double.infinity
        var right = -Double.infinity
        var words: String
        /// The other parts: their steps and where they begin.
        var rules: [(step: Int, y: Double)] = []
    }

    let diagram: SequenceDiagram
    let theme: SequenceTheme
    let places: [String: Int]
    let columns: SequenceColumns
    var y = 0.0
    var number: Int
    var bars: [[Bar]]
    var blocks: [OpenBlock] = []
    /// The line of the message just before, for bars that begin or end with it.
    var lastLine: Double?

    // Back to front.
    var backdrops: [SequencePiece] = []
    var lifelines: [SequencePiece] = []
    var busy: [SequencePiece] = []
    var lines: [SequencePiece] = []
    var notes: [SequencePiece] = []
    var tags: [SequencePiece] = []
    var heads: [SequencePiece] = []

    static func pieces(_ diagram: SequenceDiagram, _ theme: SequenceTheme) -> [SequencePiece] {
        var maker = Self(diagram, theme)
        return maker.make()
    }

    private init(_ diagram: SequenceDiagram, _ theme: SequenceTheme) {
        (self.diagram, self.theme) = (diagram, theme)
        places = Dictionary(diagram.participants.enumerated().map { ($1.id, $0) }) { first, _ in first }
        columns = SequenceColumns(diagram, places)
        number = diagram.numbering?.start ?? 1
        bars = Array(repeating: [], count: diagram.participants.count)
    }

    private mutating func make() -> [SequencePiece] {
        addHeads()
        for i in diagram.steps.indices { add(diagram.steps[i].kind, i) }
        while !blocks.isEmpty { closeBlock() }
        y += 14
        for person in bars.indices { while !bars[person].isEmpty { endBar(of: person, at: y) } }
        addLifelines(to: y + 6)
        return framed(backdrops.reversed() + lifelines + busy + lines + notes + tags + heads)
    }

    /// Puts a frame around the pieces, with its corner at the origin.
    private func framed(_ pieces: [SequencePiece]) -> [SequencePiece] {
        let title = diagram.title.isEmpty ? SequenceSource.untitled : diagram.title
        // The words beside lines are not in their boxes.
        let boxes = pieces.map { piece in
            guard case .connector(let line) = piece.content, let words = line.label else {
                return Item(content: piece.content).frame
            }
            let size = Self.size(of: words, in: line.besideWidth, SequenceSize.words)
            return Item(content: piece.content).frame.union(line.besideBox(width: size.width, height: size.height))
        }
        let area =
            (boxes.first.map { boxes.dropFirst().reduce($0) { $0.union($1) } }
            ?? Rect(x: 0, y: 0, width: 200, height: 100)).insetBy(-Size.padding)
        var frame = Editor.frame(Rect(x: 0, y: 0, width: area.width, height: area.height), titled: title)
        frame.fill = nil
        let shift = Point(x: -area.x, y: -area.y)
        return [SequencePiece(key: SequencePiece.frameKey, content: .shape(frame))]
            + pieces.map { piece in
                var item = Item(content: piece.content)
                item.frame = item.frame.offsetBy(shift)
                var moved = piece
                moved.content = item.content
                return moved
            }
    }

    static func size(of words: String, in room: Double, _ style: TextStyle) -> (width: Double, height: Double) {
        let broken = SequenceRuler.wrapped(words, style, in: room)
        return (broken.width, (Double(broken.count) * style.size * Size.line).rounded(.up))
    }

    // MARK: People

    mutating func addHeads() {
        let names = diagram.participants.map(\.title)
        let height = names.reduce(Size.boxHeight) { most, name in
            let words = SequenceRuler.wrapped(name, Size.name, in: Size.widestName)
            return max(most, Double(words.count) * Size.name.size * Size.line + 2 * Size.inset + 10)
        }
        let hasFigures = diagram.participants.contains(where: \.isActor)
        let top = hasFigures ? Size.figure + 6 : 0
        for (i, person) in diagram.participants.enumerated() {
            let (x, width, look) = (columns.x[i], columns.widths[i], theme.box(i))
            var box = Shape(
                kind: .roundedRectangle, frame: Rect(x: x - width / 2, y: top, width: width, height: height),
                fill: look.fill, stroke: look.stroke, text: person.title, textStyle: Size.name)
            box.textStyle.color = look.text
            heads.append(.init(key: SequencePiece.key(person: person.id, "box"), content: .shape(box)))
            guard person.isActor else { continue }
            // An outline without a fill, which turns white on a dark canvas as the box does.
            let figure = Shape(
                kind: .custom, frame: Rect(x: x - Size.figure / 2, y: 0, width: Size.figure, height: Size.figure),
                fill: look.fill == nil ? nil : look.stroke, stroke: look.fill == nil ? look.stroke : nil,
                path: Self.headAndShoulders)
            heads.append(
                .init(
                    key: SequencePiece.key(person: person.id, "figure"), content: .shape(figure),
                    about: "Figure of \(person.title)"))
        }
        y = top + height + 18
    }

    /// A head over shoulders.
    private static let headAndShoulders: [PathElement] = {
        let bend = 0.2 * 0.5523
        return [
            .move(x: 0.5, y: 0.02),
            .cubic(c1x: 0.5 + bend, c1y: 0.02, c2x: 0.7, c2y: 0.22 - bend, x: 0.7, y: 0.22),
            .cubic(c1x: 0.7, c1y: 0.22 + bend, c2x: 0.5 + bend, c2y: 0.42, x: 0.5, y: 0.42),
            .cubic(c1x: 0.5 - bend, c1y: 0.42, c2x: 0.3, c2y: 0.22 + bend, x: 0.3, y: 0.22),
            .cubic(c1x: 0.3, c1y: 0.22 - bend, c2x: 0.5 - bend, c2y: 0.02, x: 0.5, y: 0.02), .close,
            .move(x: 0.1, y: 0.98), .cubic(c1x: 0.1, c1y: 0.35, c2x: 0.9, c2y: 0.35, x: 0.9, y: 0.98), .close,
        ]
    }()

    mutating func addLifelines(to end: Double) {
        for (i, person) in diagram.participants.enumerated() {
            guard
                case .shape(let box) = heads.first(where: { $0.key == SequencePiece.key(person: person.id, "box") })?
                    .content
            else { continue }
            var line = Connector(
                start: .init(point: Point(x: columns.x[i], y: box.frame.maxY)),
                end: .init(point: Point(x: columns.x[i], y: end)), color: SequenceTheme.lifeline, lineWidth: 1.5)
            line.dash = .dashed
            lifelines.append(
                .init(
                    key: SequencePiece.key(person: person.id, "life"), content: .connector(line),
                    about: "Lifeline of \(person.title)", anchor: SequencePiece.key(person: person.id, "box")))
        }
    }

    // MARK: Bars

    /// Where a line that comes from one side meets somebody: at the bar on top, or their own line.
    func edge(of person: Int, toRight: Bool) -> Double {
        let count = bars[person].count
        guard count > 0 else { return columns.x[person] }
        let middle = columns.x[person] + Double(count - 1) * Size.barStep
        return middle + (toRight ? 1 : -1) * Size.bar / 2
    }

    mutating func beginBar(of person: Int, at y: Double, _ step: Int) {
        bars[person].append(Bar(step: step, from: y))
    }

    mutating func endBar(of person: Int, at y: Double) {
        guard let bar = bars[person].popLast() else { return }
        let x = columns.x[person] + Double(bars[person].count) * Size.barStep
        let look = theme.bar(person)
        let shape = Shape(
            kind: .rectangle,
            frame: Rect(x: x - Size.bar / 2, y: bar.from, width: Size.bar, height: max(12, y - bar.from)),
            fill: look.fill, stroke: look.stroke, lineWidth: 1.5)
        // Behind those that lie on it, which have ended before.
        busy.insert(
            .init(
                key: SequencePiece.key(step: bar.step, "bar"), content: .shape(shape),
                about: "\(diagram.participants[person].title) is busy"), at: 0)
    }
}
