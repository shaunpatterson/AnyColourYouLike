import Foundation

/// Sizes that a sequence diagram is laid out with, in board units.
enum SequenceSize {
    static let name = TextStyle(size: 16, bold: true, alignment: .center)
    static let note = TextStyle(size: 14, alignment: .center)
    static let tag = TextStyle(size: 13, alignment: .center)
    static let words = Connector.besideStyle
    /// How high a line of text is, as a share of its size.
    static let line = 1.25
    /// What drawing leaves free inside the edges of a box.
    static let inset = 8.0

    static let leastBox = 96.0
    static let widestName = 150.0
    static let widestWords = 210.0
    static let widestNote = 170.0
    static let widestTag = 260.0
    static let boxHeight = 48.0
    static let figure = 40.0
    /// Between the boxes of neighbors.
    static let gap = 32.0
    /// How far a message to oneself goes out.
    static let loop = 34.0
    static let bar = 12.0
    /// How far a bar on another is set aside.
    static let barStep = 6.0
    /// How far a note over several people goes past them.
    static let overhang = 34.0
    static let padding = 28.0
}

/// Where everybody stands: far enough apart for their names, and for all that is said and noted between them.
struct SequenceColumns {
    /// The middles.
    private(set) var x: [Double] = []
    let widths: [Double]

    /// So much room between two people.
    private struct Need {
        var from: Int
        var to: Int
        var width: Double
    }

    init(_ diagram: SequenceDiagram, _ places: [String: Int]) {
        widths = diagram.participants.map { participant in
            let words = SequenceRuler.wrapped(
                participant.title, SequenceSize.name, in: SequenceSize.widestName)
            return max(SequenceSize.leastBox, (words.width + 2 * SequenceSize.inset + 12).rounded(.up))
        }
        guard !widths.isEmpty else { return }
        var gaps = zip(widths, widths.dropFirst()).map { ($0 + $1) / 2 + SequenceSize.gap }
        // Near neighbors first, as their needs may already make room for the others.
        let all: [Need] = diagram.steps.flatMap { Self.needs(of: $0.kind, places) }
        let real = all.filter { $0.from >= 0 && $0.to < widths.count && $0.from < $0.to }
        let needs = real.sorted { a, b in a.to - a.from < b.to - b.from }
        for need in needs {
            let span = need.from..<need.to
            let missing = need.width - gaps[span].reduce(0, +)
            if missing > 0 {
                let share = missing / Double(span.count)
                for i in span { gaps[i] += share }
            }
        }
        x = [0]
        for (i, gap) in gaps.enumerated() { x.append(x[i] + gap.rounded(.up)) }
    }

    private static func needs(of kind: SequenceDiagram.Step.Kind, _ places: [String: Int]) -> [Need] {
        switch kind {
        case .message(let message):
            guard let from = places[message.from], let to = places[message.to] else { return [] }
            let words = min(
                SequenceSize.widestWords, SequenceRuler.natural(message.words, SequenceSize.words))
            if from == to {
                let out = SequenceSize.bar + SequenceSize.loop + min(words, Connector.uprightRoom)
                return [Need(from: from, to: from + 1, width: out + 4 * SequenceSize.inset)]
            }
            let room = words + 2 * Connector.besideInset + 2 * SequenceSize.bar
            return [Need(from: min(from, to), to: max(from, to), width: room)]
        case .note(let note):
            let ends = note.of.compactMap { places[$0] }
            guard let first = ends.min(), let last = ends.max() else { return [] }
            let width = width(of: note)
            switch note.side {
            case .right: return [Need(from: last, to: last + 1, width: width + 4 * SequenceSize.inset)]
            case .left: return [Need(from: first - 1, to: first, width: width + 4 * SequenceSize.inset)]
            case .over where first < last:
                return [Need(from: first, to: last, width: width - 2 * SequenceSize.overhang)]
                    + beside(first, last, SequenceSize.overhang)
            case .over: return beside(first, last, width / 2)
            }
        default: return []
        }
    }

    /// Room for something that goes so far past people on both sides, clear of the lines of the next.
    private static func beside(_ first: Int, _ last: Int, _ reach: Double) -> [Need] {
        [
            Need(from: first - 1, to: first, width: reach + SequenceSize.gap),
            Need(from: last, to: last + 1, width: reach + SequenceSize.gap),
        ]
    }

    /// How wide a note is, unless the people it is over are further apart.
    static func width(of note: SequenceDiagram.Note) -> Double {
        let words = SequenceRuler.wrapped(note.words, SequenceSize.note, in: SequenceSize.widestNote)
        return max(64, (words.width + 2 * SequenceSize.inset + 8).rounded(.up))
    }
}
