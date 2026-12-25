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

    init(_ diagram: SequenceDiagram, _ places: [String: Int]) {
        widths = diagram.participants.map { participant in
            let words = SequenceRuler.wrapped(
                participant.title, SequenceSize.name, in: SequenceSize.widestName)
            return max(SequenceSize.leastBox, (words.width + 2 * SequenceSize.inset + 12).rounded(.up))
        }
        guard !widths.isEmpty else { return }
        var gaps = zip(widths, widths.dropFirst()).map { ($0 + $1) / 2 + SequenceSize.gap }
        for step in diagram.steps {
            guard let need = Self.need(of: step.kind, places), gaps.indices.contains(need.gap) else { continue }
            gaps[need.gap] = max(gaps[need.gap], need.width)
        }
        x = [0]
        for (i, gap) in gaps.enumerated() { x.append(x[i] + gap.rounded(.up)) }
    }

    /// How much room a step needs between somebody and the next one, by the place of the first of them. `nil` if the
    /// boxes alone leave enough: for a note over people, and for words between any who are no neighbors.
    private static func need(
        of kind: SequenceDiagram.Step.Kind, _ places: [String: Int]
    ) -> (gap: Int, width: Double)? {
        switch kind {
        case .message(let message):
            guard let from = places[message.from], let to = places[message.to], abs(from - to) < 2 else { return nil }
            let words = min(
                SequenceSize.widestWords, SequenceRuler.natural(message.words, SequenceSize.words))
            if from == to {
                let out = SequenceSize.bar + SequenceSize.loop + min(words, Connector.uprightRoom)
                return (from, out + 4 * SequenceSize.inset)
            }
            return (min(from, to), words + 2 * Connector.besideInset + 2 * SequenceSize.bar)
        case .note(let note):
            guard note.side != .over, let person = note.of.compactMap({ places[$0] }).first else { return nil }
            return (note.side == .right ? person : person - 1, width(of: note) + 4 * SequenceSize.inset)
        default: return nil
        }
    }

    /// How wide a note is, unless the people it is over are further apart.
    static func width(of note: SequenceDiagram.Note) -> Double {
        let words = SequenceRuler.wrapped(note.words, SequenceSize.note, in: SequenceSize.widestNote)
        return max(64, (words.width + 2 * SequenceSize.inset + 8).rounded(.up))
    }
}
