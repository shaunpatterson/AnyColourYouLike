import Foundation

extension SequenceMaker {
    // MARK: Steps

    // One line for each kind of step.
    // swiftlint:disable:next cyclomatic_complexity
    mutating func add(_ kind: SequenceDiagram.Step.Kind, _ step: Int) {
        switch kind {
        case .message(let message): add(message, step)
        case .note(let note): add(note, step)
        case .activate(let id):
            guard let person = places[id] else { return }
            // The message before may have made room for it already.
            if !isBegun(by: step) { beginBar(of: person, at: lastLine ?? y, step) }
        case .deactivate(let id):
            guard let person = places[id], let bar = bars[person].last else { return }
            let end = max(lastLine ?? y, bar.from + 12)
            endBar(of: person, at: end)
            y = max(y, end + 6)
        case .open(let block, let words): open(block, words, step)
        case .branch(let words): branch(words, step)
        case .close: closeBlock()
        case .aside: break
        }
    }

    func isBegun(by step: Int) -> Bool { bars.contains { $0.contains { $0.step == step } } }

    /// A bar that begins right after a message begins with it, so its arrow ends at the bar.
    func beginner(after step: Int, at person: Int) -> Int? {
        for next in diagram.steps.indices.dropFirst(step + 1) {
            switch diagram.steps[next].kind {
            case .activate(let id): if places[id] == person { return next }
            case .deactivate, .aside: continue
            default: return nil
            }
        }
        return nil
    }

    mutating func add(_ message: SequenceDiagram.Message, _ step: Int) {
        guard let from = places[message.from], let to = places[message.to] else { return }
        var words = message.words
        if let numbering = diagram.numbering {
            words = "\(number)." + (words.isEmpty ? "" : " \(words)")
            number += numbering.step
        }
        let toRight = to >= from
        let start = edge(of: from, toRight: toRight)
        let bar = message.bar == .begins ? step : beginner(after: step, at: to)
        if let bar { beginBar(of: to, at: 0, bar) }
        let end = edge(of: to, toRight: to == from ? true : !toRight)
        var line = Connector(
            start: .init(point: Point(x: start, y: 0), arrow: message.isTwoWay),
            end: .init(point: Point(x: end, y: 0), arrow: message.tip != .bare || message.isTwoWay),
            color: theme.color(of: from))
        if message.isDashed { line.dash = .dashed }
        line.tip = message.tip == .open ? .open : message.tip == .cross ? .cross : nil
        if !words.isEmpty { (line.label, line.labelBeside) = (words, true) }
        let place = from == to ? setLoop(&line, words) : setLevel(&line, words)
        if let bar, let last = bars[to].indices.last, bars[to][last].step == bar { bars[to][last].from = place }
        lines.append(
            .init(
                key: SequencePiece.key(step: step, "line"), content: .connector(line),
                about: from == to
                    ? "\(diagram.participants[from].title) to itself"
                    : "from \(diagram.participants[from].title) to \(diagram.participants[to].title)"))
        if message.bar == .ends { endBar(of: from, at: place) }
        lastLine = place
    }

    mutating func setLevel(_ line: inout Connector, _ words: String) -> Double {
        let size = words.isEmpty ? (width: 0, height: 0) : Self.size(of: words, in: line.besideWidth, Size.words)
        y += 8 + size.height + (words.isEmpty ? 0 : Connector.besideGap + 1)
        (line.start.point.y, line.end.point.y) = (y, y)
        reach(line.start.point.x, line.end.point.x)
        defer { y += 14 }
        return y
    }

    /// Out to the right and back, with the words beside it.
    mutating func setLoop(_ line: inout Connector, _ words: String) -> Double {
        let size = words.isEmpty ? (width: 0, height: 0) : Self.size(of: words, in: Connector.uprightRoom, Size.words)
        let height = max(24, size.height - 8)
        y += 12
        // From the outer side of the two, so that it goes out as far whatever bars there are.
        line.loop = Size.loop + line.end.point.x - line.start.point.x
        (line.start.point.y, line.end.point.y) = (y, y + height)
        reach(line.start.point.x, line.start.point.x + (line.loop ?? 0) + Connector.besideInset + size.width)
        y += height
        defer { y += 14 }
        return y
    }

    mutating func add(_ note: SequenceDiagram.Note, _ step: Int) {
        let ends = note.of.compactMap { places[$0] }
        guard let first = ends.min(), let last = ends.max() else { return }
        var width = SequenceColumns.width(of: note)
        if first < last { width = max(width, columns.x[last] - columns.x[first] + 2 * Size.overhang) }
        let words = Self.size(of: note.words, in: width - 2 * Size.inset, Size.note)
        let height = max(32, words.height + 2 * Size.inset + 2)
        let left =
            switch note.side {
            case .over: (columns.x[first] + columns.x[last]) / 2 - width / 2
            case .left: columns.x[first] - 2 * Size.inset - width
            case .right: edge(of: last, toRight: true) + 2 * Size.inset
            }
        y += 6
        let look = theme.note
        var shape = Shape(
            kind: .rectangle, frame: Rect(x: left, y: y, width: width, height: height), fill: look.fill,
            stroke: look.stroke, lineWidth: 1, text: note.words, textStyle: Size.note)
        shape.textStyle.color = look.text
        let names = note.of.map { diagram.name(of: $0) }.formatted(.list(type: .and))
        notes.append(
            .init(key: SequencePiece.key(step: step, "note"), content: .shape(shape), about: "Note about \(names)"))
        reach(left, left + width)
        y += height + 10
        lastLine = nil
    }
}
