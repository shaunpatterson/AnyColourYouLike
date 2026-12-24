import Foundation
import Observation

/// The outline as it is being worked with: which rows are open, what is searched for, and the row in hand.
///
/// The row in hand is what is selected on the board, so the commands of the menus work on it too.
@Observable
public final class OutlineSession {
    @ObservationIgnored public let controller: CanvasController
    public private(set) var outline: BoardOutline
    /// The rows to show: all that match while searching, and otherwise those in rows that are open.
    public private(set) var rows: [BoardOutline.Row] = []
    /// The row in hand.
    public private(set) var chosen: UUID?
    /// The row whose words are being typed.
    public private(set) var renaming: UUID?
    public var query = "" { didSet { if query != oldValue { arrange() } } }
    /// Whether what is searched for is being typed.
    public var isSearching = false
    /// Whether keys go to the outline rather than the board.
    public var hasKeys = false
    /// The rows that are not as they are at first: frames open, and the lines of an item put away.
    private var flipped: Set<UUID> = []
    @ObservationIgnored private var revision: Int

    private var editor: Editor { controller.editor }

    public init(controller: CanvasController) {
        self.controller = controller
        (outline, revision) = (controller.outline, controller.editor.revision)
        arrange()
        followSelection()
    }

    // MARK: Keeping up

    /// The board's state to show, which stays the same while something is dragged or typed there.
    public var due: Int { controller.isDragging || controller.editingItem != nil ? revision : editor.revision }

    public func refresh() {
        let words = outline.words
        (outline, revision) = (controller.outline, editor.revision)
        outline.words = words
        arrange()
        followSelection()
    }

    /// Takes in what drawings and pictures say.
    public func read(_ words: [UUID: String]) {
        guard words != outline.words else { return }
        outline.words = words
        arrange()
    }

    /// Takes the row in hand from what is selected on the board, and opens the rows it is in.
    public func followSelection() {
        let row = outline.row(selected: editor.selection)
        guard row?.id != chosen else { return }
        chosen = row?.id
        var parent = row?.parent
        while let id = parent, let above = outline.row(id) {
            if !isOpen(above) { setOpen(id, true) }
            parent = above.parent
        }
    }

    private func arrange() {
        let next = query.isEmpty ? openRows : outline.matches(query)
        // Most changes to a board leave the rows as they are, and a long list takes a while to look through.
        if next != rows { rows = next }
    }

    private var openRows: [BoardOutline.Row] {
        var closed = Int.max
        return outline.rows.filter { row in
            if row.depth > closed { return false }
            closed = row.hasRowsInside && !isOpen(row) ? row.depth : .max
            return true
        }
    }

    // MARK: Rows

    public func isOpen(_ row: BoardOutline.Row) -> Bool { (row.itemCount > 0) != flipped.contains(row.id) }

    public func setOpen(_ id: UUID, _ open: Bool) {
        guard let row = outline.row(id), row.hasRowsInside, isOpen(row) != open else { return }
        flipped.formSymmetricDifference([id])
        arrange()
    }

    /// Selects what the row stands for.
    public func choose(_ id: UUID?) {
        endRenaming()
        controller.editingItem = nil
        controller.tool = .select
        editor.selection = id.map(outline.members(of:)) ?? []
        chosen = id
    }

    /// Takes the first row that was found in hand, unless the row in hand was found too.
    public func chooseFirst() {
        if let first = rows.first, !rows.contains(where: { $0.id == chosen }) { choose(first.id) }
    }

    // MARK: Words

    /// The words of a row that can be typed over. `nil` for those with none, or several, such as tables and groups.
    public func words(of id: UUID) -> String? {
        guard !controller.isReading, !outline.hidden.contains(id), let item = editor.item(id),
            editor.board.isEditable(item)
        else { return nil }
        return item.ownWords
    }

    /// Whether the row has such words. Told from the outline, so that whoever asks is not told of every change to the
    /// board.
    public func canRename(_ id: UUID) -> Bool {
        !controller.isReading && !outline.hidden.contains(id)
            && outline.item(id).map { $0.ownWords != nil && outline.board.isEditable($0) } ?? false
    }

    public func beginRenaming(_ id: UUID) {
        guard words(of: id) != nil else { return }
        if chosen != id { choose(id) }
        renaming = id
    }

    /// Gives the row its new words, which is one step to undo.
    public func rename(_ id: UUID, to text: String) {
        if let old = words(of: id), old != text { editor.setText(text, of: id) }
        refresh()
    }

    public func endRenaming() { if renaming != nil { renaming = nil } }

    // MARK: Changing the board

    /// `view` is the part of the board in sight.
    public func addNote(in view: Rect?) { begin(controller.addNote(in: view)) }
    public func addFrame(in view: Rect?) { begin(controller.addFrame(in: view)) }

    private func begin(_ id: UUID) {
        query = ""
        refresh()
        beginRenaming(id)
    }

    /// Deletes the row in hand and takes the next one.
    public func delete() {
        guard !controller.isReading, let chosen, let place = rows.firstIndex(where: { $0.id == chosen }) else { return }
        let going = Set(outline.rows[outline.branch(of: chosen)].map(\.id))
        let next = rows[place...].first { !going.contains($0.id) } ?? rows[..<place].last
        editor.selection = outline.members(of: chosen)
        editor.delete()
        refresh()
        if outline.row(chosen) == nil { choose(next?.id) }
    }
}
