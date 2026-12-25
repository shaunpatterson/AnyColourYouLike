import AnyColourCore
import Foundation
import UniformTypeIdentifiers

/// Lists and pieces of spreadsheets, of which every row becomes a sticky note.
extension AppModel {
    /// Asks what was copied last, without reading it, for the command to know whether it can do anything.
    func lookAtClipboard(_ pasteboard: any SystemPasteboard) {
        let holdsWords = pasteboard.mayHoldWords
        // Or every menu would be made again for nothing.
        if clipboardHoldsWords != holdsWords { clipboardHoldsWords = holdsWords }
    }

    func pasteAsNotes(from pasteboard: any SystemPasteboard) async {
        guard let editor else { return }
        let reading: Task<RowList, any Error>
        if let words = await pasteboard.words() {
            reading = Task.detached { try RowList(pasted: words) }
        } else if case .file(let data, let name) = await pasteboard.contents().first, Self.isText(name) {
            reading = Task.detached { try Self.rows(in: data, named: name) }
        } else {
            error = "There are no words to paste. Copy a list or some cells first."
            return
        }
        do {
            let rows = try await reading.value
            // The board may have closed while this ran.
            if self.editor === editor { place(rows, at: nil) }
        } catch InterchangeError.tooLarge {
            error = "That is too much to paste at once. Copy a part of it."
        } catch {
            self.error = "That file could not be read."
        }
    }

    /// Puts a note for each row around `point`, or else in the middle of the view beside what is there, as one undo
    /// step, and says so if something was left out.
    func place(_ rows: RowList, at point: Point?) {
        guard let editor, let controller else { return }
        guard !rows.rows.isEmpty else {
            error = "There are no words in that."
            return
        }
        let centre = point ?? visibleRect?.center ?? .zero
        controller.tool = .select
        guard let area = editor.insertNotes(rows.notes, controller.styles, around: centre, besideOthers: point == nil)
        else { return }
        if visibleRect?.encloses(area) != true { show(area.insetBy(-40)) }
        if let words = rows.whatIsMissing { error = words }
    }

    /// Takes what was dragged in from another app and dropped at `point`.
    func take(dropped incoming: [Incoming], at point: Point) async {
        var others: [Incoming] = []
        var lists: [RowList] = []
        for one in incoming {
            let reading = Task.detached { one.rows }
            if let rows = await reading.value { lists.append(rows) } else { others.append(one) }
        }
        if !others.isEmpty || lists.isEmpty { await place(others, at: point) }
        for (i, rows) in lists.enumerated() { place(rows, at: i == 0 && others.isEmpty ? point : nil) }
    }

    private static func isText(_ name: String) -> Bool {
        UTType(filenameExtension: URL(filePath: name).pathExtension)?.conforms(to: .plainText) == true
    }

    nonisolated private static func rows(in data: Data, named name: String) throws -> RowList {
        let kind = URL(filePath: name).pathExtension.lowercased()
        if RowList.fileExtensions.contains(kind) { return try RowList(data, fileExtension: kind) }
        guard let text = String(data: data, encoding: .utf8) else { throw InterchangeError.unrecognised }
        return try RowList(pasted: text)
    }
}

extension Incoming {
    /// The rows of a `.csv` or `.tsv` file. `nil` for anything else, and for one that cannot be read or has nothing
    /// in it, which is still a file to keep.
    var rows: RowList? {
        guard case .file(let data, let name) = self else { return nil }
        let kind = URL(filePath: name).pathExtension.lowercased()
        guard RowList.fileExtensions.contains(kind), let list = try? RowList(data, fileExtension: kind),
            !list.rows.isEmpty
        else { return nil }
        return list
    }
}

extension RowList {
    /// What was left out, of which the rest is on the board.
    var whatIsMissing: String? {
        var parts: [String] = []
        if skipped > 0 {
            let rest = skipped == 1 ? "1 more was" : "\(skipped.formatted()) more were"
            parts.append("Only the first \(Self.rowLimit.formatted()) rows became notes. \(rest) left out.")
        }
        if shortened > 0 {
            let notes = shortened == 1 ? "1 row was" : "\(shortened.formatted()) rows were"
            parts.append("\(notes) too long for a note, so the end was left out.")
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }
}

/// Pastes a list, or cells of a spreadsheet, as a sticky note for each row.
struct PasteNotesItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Paste as Sticky Notes") { Task { await model.pasteAsNotes(from: GeneralPasteboard()) } }
            .disabled(!model.clipboardHoldsWords || model.editor?.isReadOnly != false)
            .accessibilityIdentifier("pasteAsNotes")
    }
}
