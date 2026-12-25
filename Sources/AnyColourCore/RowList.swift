import Foundation

/// A list or a piece of a spreadsheet, as rows of cells. It comes from a stranger, so it is bounded.
package struct RowList: Equatable, Sendable {
    package static let fileExtensions = ["csv", "tsv"]
    /// As many as any import may bring.
    package static let rowLimit = ImportLimit.entries
    /// In a row. More would make no note that anybody reads.
    package static let cellLimit = 100
    /// In a row, line breaks between its cells included. Scalars, not characters: one character can carry any number
    /// of combining marks.
    package static let textLimit = 10_000

    /// The words of each row that has any. Empty cells are left out.
    package private(set) var rows: [[String]] = []
    /// Rows past the limit.
    package private(set) var skipped = 0
    /// Rows that lost cells or words.
    package private(set) var shortened = 0

    /// What each row says on a note: a line for every cell.
    package var notes: [String] { rows.map { $0.joined(separator: "\n") } }

    /// Words copied in another app: lines, with or without the marks of a list, or cells of a spreadsheet.
    package init(pasted text: String) throws {
        let bytes = Self.withoutMark(Array(text.utf8))
        guard bytes.count <= ImportLimit.bytes else { throw InterchangeError.tooLarge }
        // Spreadsheets put tabs between the cells they copy. Without any, every row is one cell: a line.
        let hasTabs = bytes.contains(RowScanner.tab)
        if !hasTabs, let separator = RowScanner.separator(ofPasted: bytes) {
            read(RowScanner(bytes, separator: separator, quoting: .always)) { $0 }
        } else {
            read(RowScanner(bytes, separator: RowScanner.tab, quoting: .whenNeeded), ListMark.removed)
        }
    }

    /// The contents of a `.csv` or `.tsv` file.
    package init(_ data: Data, fileExtension: String) throws {
        guard data.count <= ImportLimit.bytes else { throw InterchangeError.tooLarge }
        guard let text = Self.text(data) else { throw InterchangeError.unrecognised }
        var bytes = Self.withoutMark(Array(text.utf8))
        var separator = RowScanner.tab
        if fileExtension.lowercased() != "tsv" {
            if let told = RowScanner.told(bytes) {
                separator = told
                bytes.removeFirst("sep=;".utf8.count)
            } else {
                separator = RowScanner.separator(ofFile: bytes)
            }
        }
        read(RowScanner(bytes, separator: separator, quoting: .always)) { $0 }
    }

    /// Excel writes its files in one of three ways, depending on its version and on the format that was chosen.
    private static func text(_ data: Data) -> String? {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16)
        }
        // No text has these, and whatever else it is would only make notes of nonsense.
        if data.contains(0) { return nil }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252)
            ?? String(data: data, encoding: .isoLatin1)
    }

    /// Without the byte order mark that some files begin with.
    private static func withoutMark(_ bytes: [UInt8]) -> [UInt8] {
        bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? Array(bytes.dropFirst(3)) : bytes
    }

    private mutating func read(_ scanner: RowScanner, _ change: ([String]) -> [String]) {
        var scanner = scanner
        while let row = scanner.next() {
            let (cells, isCut) = Self.bounded(change(row.cells))
            if cells.isEmpty { continue }
            if rows.count == Self.rowLimit {
                skipped += 1
            } else {
                rows.append(cells)
                if isCut || row.isCut { shortened += 1 }
            }
        }
    }

    private static func bounded(_ cells: [String]) -> ([String], isCut: Bool) {
        var room = textLimit
        for (i, cell) in cells.enumerated() {
            let length = cell.unicodeScalars.count
            guard length > room else {
                room -= length + 1
                continue
            }
            let rest = room > 0 ? [String(cell.unicodeScalars.prefix(room))] : []
            return (cells.prefix(i) + rest, true)
        }
        return (cells, false)
    }
}

/// The marks at the start of the lines of a list, which a note has no use for.
enum ListMark {
    private static let bullets: Set<Character> = [
        "-", "–", "*", "+", "•", "‣", "◦", "·", "∙", "●", "○", "▪", "▫", "■", "□", "⁃", "☐", "☑", "☒",
    ]
    private static let boxes = ["[ ]", "[x]", "[X]"]
    /// Longer numbers are years, and other things worth keeping.
    private static let longestNumber = 3

    /// The cells of a row without the mark. Word processors put a tab after it, which makes it a cell of its own.
    static func removed(from cells: [String]) -> [String] {
        guard let first = cells.first else { return cells }
        if cells.count == 1 { return [removed(from: first)].filter { !$0.isEmpty } }
        return removed(from: first + " ").isEmpty ? removed(from: Array(cells.dropFirst())) : cells
    }

    private static func removed(from line: String) -> String {
        guard let end = end(of: line) else { return line }
        var rest = line[end...].drop(while: \.isWhitespace)
        if let box = boxes.first(where: rest.hasPrefix), rest.dropFirst(box.count).first?.isWhitespace != false {
            rest = rest.dropFirst(box.count).drop(while: \.isWhitespace)
        }
        return String(rest)
    }

    /// Where the mark ends, if there is one with a space after it.
    private static func end(of line: String) -> String.Index? {
        var end = line.startIndex
        if let first = line.first, bullets.contains(first) {
            end = line.index(after: end)
        } else {
            let digits = line.prefix { $0.isASCII && $0.isNumber }
            guard (1...longestNumber).contains(digits.count), let dot = line[digits.endIndex...].first,
                ".)".contains(dot)
            else { return nil }
            end = line.index(after: digits.endIndex)
        }
        return end < line.endIndex && line[end].isWhitespace ? end : nil
    }
}
