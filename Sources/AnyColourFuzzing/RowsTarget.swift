import AnyColourCore
import Foundation

/// Lists and spreadsheets as text: copied, or in a file.
@MainActor
enum RowsTarget {
    static func rows(_ choices: Choices, _ folder: URL) async throws {
        let list = choices.below(2) == 0 ? try thereAndBack(choices) : read(choices)
        guard let list else { return }
        try isBounded(list)
        let board = Board(title: "")
        let editor = Editor(board: board)
        editor.insertNotes(list.notes, InsertStyles(), around: .zero, besideOthers: true)
        try require(editor.board.items.map(\.text) == list.notes, "a note is missing or has other words")
        try require(editor.selection.count == list.rows.count, "not every note is selected")
        for (i, item) in editor.board.items.enumerated() {
            let isApart = editor.board.items[(i + 1)...].allSatisfy { !$0.frame.intersects(item.frame) }
            try require(isApart, "two notes lie on each other")
        }
        try Checks.canBeRead(editor.board, "as pasted")
        try Checks.isSettled(editor, "as pasted")
        try await Checks.survivesSaving(editor.board, choices, in: folder)
        editor.undo()
        try require(editor.board == board && !editor.canUndo, "one undo does not take the notes away")
    }

    private static func isBounded(_ list: RowList) throws {
        try require(list.rows.count <= RowList.rowLimit, "\(list.rows.count) rows were let in")
        for (row, note) in zip(list.rows, list.notes) {
            try require((1...RowList.cellLimit).contains(row.count), "a row of \(row.count) cells")
            try require(row.allSatisfy { !$0.isEmpty }, "an empty cell")
            try require(note.unicodeScalars.count <= RowList.textLimit, "a long text was let in")
            let isClean = note.unicodeScalars.allSatisfy {
                $0.properties.generalCategory != .control || $0 == "\n" || $0 == "\t"
            }
            try require(isClean, "a control character was let in")
        }
    }

    // MARK: Written as a spreadsheet does

    /// Words that need care. None begins with the mark of a list.
    private static let cells = [
        "word", "two words", "", "a\nb", "say \"hi\"", "\"", "\"\"", "\"quoted\"", "1,5", "a;b", "a\tb", "=SUM(A1:A9)",
        "é 日本", "👩‍👩‍👧‍👦", "\u{301}x", "sep=;", "'",
    ]

    /// Every cell has to come back from what is copied, and from a file.
    private static func thereAndBack(_ choices: Choices) throws -> RowList {
        let table = choices.several(upTo: 12) { _ in choices.several(upTo: 5) { _ in choices.pick(cells) } }
        let lineEnd = choices.pick(["\n", "\r\n", "\r"])
        func written(_ separator: String) -> String {
            table.map { $0.map { quoted($0, separator) }.joined(separator: separator) }.joined(separator: lineEnd)
        }
        let list: RowList
        switch choices.below(3) {
        case 0:
            // Without a tab, a table may be anything.
            let text = "\t" + written("\t")
            choices.note(text)
            list = try RowList(pasted: text)
        case 1:
            let text = choices.pick(["", "\u{FEFF}"]) + written("\t")
            choices.note(text)
            list = try RowList(Data(text.utf8), fileExtension: "tsv")
        default:
            let separator = choices.pick([",", ";"])
            let text = "sep=\(separator)\(lineEnd)" + written(separator)
            choices.note(text)
            list = try RowList(Data(text.utf8), fileExtension: "csv")
        }
        let wanted = table.map { $0.filter { !$0.isEmpty } }.filter { !$0.isEmpty }
        try require(list.rows == wanted, "\(wanted) came back as \(list.rows)")
        try require(list.skipped == 0 && list.shortened == 0, "something small was cut short")
        return list
    }

    private static func quoted(_ cell: String, _ separator: String) -> String {
        guard cell.contains(where: { $0.isNewline || $0 == "\"" }) || cell.contains(separator) else { return cell }
        return "\"" + cell.replacing("\"", with: "\"\"") + "\""
    }

    // MARK: Written by anybody

    private static func read(_ choices: Choices) -> RowList? {
        let marks = ["- ", "• ", "1. ", "2) ", "- [x] ", "\"", "", "•\t", "\t", "sep=;\n", "\u{FEFF}"]
        let ends = ["\n", "\r\n", "\r", ",", ";", "\t", "\"", "\"\"", ", ", "\u{0B}", "\n\n"]
        var text = choices.several(upTo: 20) { _ in
            choices.pick(marks) + choices.words() + choices.pick(ends)
        }.joined()
        if choices.once(in: 30) { text = String(repeating: text, count: 200) }
        if choices.once(in: 60) { text += String(repeating: choices.pick(ends), count: 30_000) }
        var bytes = Data(text.utf8)
        if choices.once(in: 3) { bytes = choices.damagedBytes(bytes) }
        choices.note(bytes.text)
        let kind = choices.pick(["", "csv", "tsv"])
        return try? kind.isEmpty ? RowList(pasted: bytes.text) : RowList(bytes, fileExtension: kind)
    }
}
