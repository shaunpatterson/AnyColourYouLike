import Foundation

/// Neater handwriting shown in place of what was written, until it is kept or dropped.
public struct NeatPreview: Sendable {
    /// Half way evens out writing while it still looks like the writer's.
    public static let usualStrength = 0.5

    /// 0 shows the writing as it is, 1 as neat as it gets.
    public var strength = Self.usualStrength { didSet { mix() } }
    private let items: [(id: UUID, strokes: [Stroke])]
    private let neatening: Neatening
    private var shown: [UUID: [Stroke]] = [:]

    /// The drawings of a selection are read together, because one line of writing may be spread over several.
    init(_ items: [(id: UUID, strokes: [Stroke])]) {
        self.items = items
        neatening = Neatening(items.flatMap(\.strokes))
        mix()
    }

    /// Whether there is anything to neaten.
    public var foundWriting: Bool { !neatening.isEmpty }

    private mutating func mix() {
        var rest = neatening.strokes(at: strength)[...]
        for item in items {
            shown[item.id] = Array(rest.prefix(item.strokes.count))
            rest = rest.dropFirst(item.strokes.count)
        }
    }

    /// Puts the neater writing into `board`. A drawing that has changed since is left as it is.
    func apply(to board: inout Board) {
        for item in items {
            guard let index = board.items.firstIndex(where: { $0.id == item.id }),
                board.items[index].content == .ink(item.strokes), board.isEditable(board.items[index]),
                let neater = shown[item.id]
            else { continue }
            board.items[index].content = .ink(neater)
        }
    }

    /// Whether every drawing it was made from has since changed or gone.
    func isStale(on board: Board) -> Bool {
        !items.contains { item in
            board.items.contains { $0.id == item.id && $0.content == .ink(item.strokes) }
        }
    }
}

public extension CanvasController {
    private var handwriting: [(id: UUID, strokes: [Stroke])] {
        editor.selectedItems.compactMap { item in
            guard editor.board.isEditable(item), case .ink(let strokes) = item.content else { return nil }
            return (item.id, strokes)
        }
    }

    /// Whether drawings that can be changed are selected.
    var canNeaten: Bool { !handwriting.isEmpty }

    /// Shows the selected handwriting neater, without changing the board yet.
    func beginNeatening() {
        finishNeatening()
        let items = handwriting
        if !items.isEmpty { neatening = NeatPreview(items) }
    }

    func neaten(by strength: Double) { neatening?.strength = strength }

    /// Keeps the writing as it is shown, as one step to undo.
    func finishNeatening() {
        guard let preview = neatening else { return }
        neatening = nil
        editor.change { preview.apply(to: &$0) }
    }

    /// Goes back to the writing as it was.
    func cancelNeatening() { neatening = nil }

    /// Ends the preview if its drawings were deleted or changed in the meantime, here or by someone else.
    func checkNeatening() {
        if neatening?.isStale(on: editor.board) == true { neatening = nil }
    }

    /// The board as it should be drawn now.
    var shownBoard: Board {
        var board = editor.board
        neatening?.apply(to: &board)
        return board
    }
}
