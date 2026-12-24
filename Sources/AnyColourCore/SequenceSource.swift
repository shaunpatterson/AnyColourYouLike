import Foundation

/// Kept with the frame of a sequence diagram, so that it can be opened and changed again.
///
/// Everything in the frame is an ordinary item. Versions of the app that know nothing of this show the same picture.
public struct SequenceSource: Codable, Equatable, Sendable {
    /// What a diagram without a title is called.
    public static let untitled = "Sequence Diagram"

    /// The diagram, as Mermaid writes it.
    public let text: String
    /// The name of a `SequenceTheme`.
    public let theme: String?

    init(_ diagram: SequenceDiagram, _ theme: SequenceTheme) { (text, self.theme) = (diagram.text, theme.rawValue) }

    /// Never fails: a diagram that cannot be read is an empty one.
    public init(from decoder: any Decoder) {
        let values = try? decoder.container(keyedBy: CodingKeys.self)
        text = (try? values?.decode(String.self, forKey: .text)) ?? ""
        theme = try? values?.decode(String.self, forKey: .theme)
    }

    var diagram: SequenceDiagram { SequenceDiagram.reading(text).diagram }
    var look: SequenceTheme { theme.flatMap(SequenceTheme.init) ?? .spectrum }
}

/// Says which part of a sequence diagram an item is, and where it was put: that tells whether somebody has moved it.
public struct SequencePart: Codable, Equatable, Sendable {
    /// As in `SequencePiece`.
    let key: String
    /// Measured from the corner of the diagram.
    let place: Rect
    /// What it stands for, which is said along with what is written on it.
    public let about: String?
}

public extension Item {
    /// The frame of a sequence diagram.
    var sequence: SequenceSource? {
        guard case .shape(let shape) = content, shape.container == true else { return nil }
        return shape.sequence
    }
}

public extension SequenceDiagram {
    /// The diagram as things on a board, back to front, with the corner of its frame at the origin.
    func items(_ theme: SequenceTheme = .spectrum) -> [Item] {
        let pieces = SequenceMaker.pieces(self, theme)
        let ids = Dictionary(pieces.map { ($0.key, UUID()) }) { first, _ in first }
        let frame = ids[SequencePiece.frameKey]
        return pieces.map { piece in
            var item = Item(id: ids[piece.key] ?? UUID(), content: piece.content)
            item.meta.part = SequencePart(key: piece.key, place: item.frame, about: piece.about)
            if case .shape(var shape) = item.content, item.id == frame {
                shape.sequence = SequenceSource(self, theme)
                item.content = .shape(shape)
            } else {
                item.meta.container = frame
            }
            if case .connector(var line) = item.content, let anchor = piece.anchor {
                line.start.item = ids[anchor]
                item.content = .connector(line)
            }
            return item
        }
    }
}
