import AnyColourCore
import Foundation

/// The ways VoiceOver can jump about the board, past everything of another kind.
enum CanvasRotor: CaseIterable {
    case frames, lines

    var name: String {
        switch self {
        case .frames: "Frames"
        case .lines: "Lines"
        }
    }

    private var kind: BoardOutline.Row.Kind {
        switch self {
        case .frames: .frame
        case .lines: .line
        }
    }

    /// The next frame or line in the outline, from any item or from the start or end. Also one that is out of sight.
    func next(after id: UUID?, back: Bool, matching words: String, in outline: BoardOutline) -> UUID? {
        let order = back ? Array(outline.rows.reversed()) : outline.rows
        let start = order.firstIndex { $0.id == id }.map { $0 + 1 } ?? 0
        return order[start...].first { row in
            row.kind == kind && (words.isEmpty || outline.spoken(row).localizedCaseInsensitiveContains(words))
        }?
        .id
    }
}
