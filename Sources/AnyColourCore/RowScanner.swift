import Foundation

/// Takes text with a separator between its cells apart, one row at a time.
///
/// It looks at bytes, because a separator followed by a combining mark is one character with it, and a carriage return
/// one with the line feed. It never goes over the same place more than a few times, whatever quotation marks there are.
struct RowScanner {
    enum Quoting {
        /// As in a CSV file: a cell that starts with a quotation mark is a quoted one.
        case always
        /// As spreadsheets copy cells: only one with a tab or a line break in it is in quotes, or perhaps one with
        /// quotation marks. Others that start with a quotation mark just do.
        case whenNeeded
    }

    struct Row {
        /// Those with something in them, up to the limit.
        var cells: [String] = []
        /// Of cells, with the empty ones.
        var count = 0
        var isCut = false
        /// Whether a separator has a space after it, as in a sentence.
        var isSpaced = false
    }

    static let tab = UInt8(ascii: "\t")
    private static let quote = UInt8(ascii: "\"")
    private static let space = UInt8(ascii: " ")
    private static let lineFeed = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")
    /// A scalar takes four at most.
    private static let byteLimit = 4 * (RowList.textLimit + 1)

    private let bytes: [UInt8]
    private let separator: UInt8
    private let quoting: Quoting
    private var at = 0

    init(_ bytes: [UInt8], separator: UInt8, quoting: Quoting) {
        (self.bytes, self.separator, self.quoting) = (bytes, separator, quoting)
    }

    // MARK: Rows and cells

    /// The next row, which may be an empty one.
    mutating func next() -> Row? {
        guard at < bytes.count else { return nil }
        var row = Row()
        while true {
            let (words, isCut) = cell()
            row.count += 1
            if !words.isEmpty {
                if row.cells.count < RowList.cellLimit { row.cells.append(words) } else { row.isCut = true }
            }
            if isCut { row.isCut = true }
            guard at < bytes.count, bytes[at] == separator else { break }
            at += 1
            if isLoose(at) { row.isSpaced = true }
        }
        if at < bytes.count {
            at += bytes[at] == Self.carriageReturn && at + 1 < bytes.count && bytes[at + 1] == Self.lineFeed ? 2 : 1
        }
        return row
    }

    private func isEnd(_ i: Int) -> Bool { i == bytes.count || bytes[i] == separator || isLineEnd(i) }

    private func isLineEnd(_ i: Int) -> Bool { bytes[i] == Self.lineFeed || bytes[i] == Self.carriageReturn }

    /// A space, but not one before a quoted cell.
    private func isLoose(_ i: Int) -> Bool {
        guard i < bytes.count, bytes[i] == Self.space else { return false }
        let start = firstLetter(from: i)
        return start == bytes.count || bytes[start] != Self.quote
    }

    private func firstLetter(from i: Int) -> Int {
        var i = i
        while i < bytes.count, bytes[i] == Self.space { i += 1 }
        return i
    }

    /// Takes the cell that starts here, and stops at what ends it.
    private mutating func cell() -> (String, isCut: Bool) {
        let start = at
        var letters: [UInt8] = []
        let opening = quoting == .always ? firstLetter(from: at) : at
        if let (words, end) = quoted(from: opening) { (letters, at) = (words, end) }
        let rest = at
        while !isEnd(at) { at += 1 }
        // Copied only when quotation marks came out of it.
        let words = rest == start ? bytes[start..<at] : (letters + bytes[rest..<at])[...]
        return Self.words(words)
    }

    /// The contents of a quoted cell, and where the quotation mark at its end is behind us. Two in a row stand for one.
    private func quoted(from start: Int) -> ([UInt8], end: Int)? {
        guard start < bytes.count, bytes[start] == Self.quote else { return nil }
        var letters: [UInt8] = []
        var (i, isNeeded) = (start + 1, quoting == .always)
        while i < bytes.count {
            if bytes[i] == Self.quote {
                guard i + 1 < bytes.count, bytes[i + 1] == Self.quote else {
                    return isNeeded && (quoting == .always || isEnd(i + 1)) ? (letters, i + 1) : nil
                }
                isNeeded = true
                i += 1
            } else if bytes[i] == Self.tab || isLineEnd(i) {
                isNeeded = true
            }
            letters.append(bytes[i])
            i += 1
        }
        // It never ends, so it was no such mark.
        return nil
    }

    /// Text for a note: one kind of line break, and nothing that cannot be seen.
    private static func words(_ letters: ArraySlice<UInt8>) -> (String, isCut: Bool) {
        // The cut may be in the middle of a scalar, which is past the limit anyway.
        // swiftlint:disable:next optional_data_string_conversion
        let text = String(decoding: letters.prefix(byteLimit), as: UTF8.self)
        var clean = String.UnicodeScalarView()
        var last: Unicode.Scalar?
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\n" where last == "\r": break
            // Spreadsheets and word processors have line breaks of their own.
            case "\n", "\r", "\u{0B}", "\u{0C}", "\u{85}", "\u{2028}", "\u{2029}": clean.append("\n")
            case "\t": clean.append(scalar)
            default: if scalar.properties.generalCategory != .control { clean.append(scalar) }
            }
            last = scalar
        }
        return (String(clean).trimmingCharacters(in: .whitespacesAndNewlines), letters.count > byteLimit)
    }
}

// MARK: Which separator

extension RowScanner {
    private static let comma = UInt8(ascii: ",")
    private static let semicolon = UInt8(ascii: ";")
    /// Enough to tell.
    private static let sample = 50

    /// What Excel has been told in the first line, as `sep=;`.
    static func told(_ bytes: [UInt8]) -> UInt8? {
        let start = Array("sep=".utf8)
        guard bytes.count > start.count, bytes.starts(with: start),
            [comma, semicolon, tab].contains(bytes[start.count])
        else { return nil }
        let scanner = Self(bytes, separator: tab, quoting: .always)
        return bytes.count == start.count + 1 || scanner.isLineEnd(start.count + 1) ? bytes[start.count] : nil
    }

    /// The one that makes the most rows of the same length. Semicolons come first: a CSV has them where the comma is
    /// part of a number, and then there may be as many of either.
    static func separator(ofFile bytes: [UInt8]) -> UInt8 {
        var best = (separator: comma, rows: 0)
        for separator in [semicolon, comma, tab] {
            var scanner = Self(bytes, separator: separator, quoting: .always)
            var lengths: [Int: Int] = [:]
            for _ in 0..<sample {
                guard let row = scanner.next() else { break }
                if row.count > 1 { lengths[row.count, default: 0] += 1 }
            }
            let alike = lengths.values.max() ?? 0
            if alike > best.rows { best = (separator, alike) }
        }
        return best.separator
    }

    /// That of a CSV which was copied as text. Sentences and numbers have commas too, so without good reason
    /// there is none.
    static func separator(ofPasted bytes: [UInt8]) -> UInt8? {
        [semicolon, comma].first { bytes.contains($0) && isTable(bytes, $0) }
    }

    private static func isTable(_ bytes: [UInt8], _ separator: UInt8) -> Bool {
        var scanner = Self(bytes, separator: separator, quoting: .always)
        var (rows, wide, numbers) = (0, 0, 0)
        while rows < sample, let row = scanner.next() {
            if row.cells.isEmpty { continue }
            guard row.count > 1, !row.isSpaced else { return false }
            rows += 1
            if row.cells.count > 1 { wide += 1 }
            if separator == comma, isNumber(row) { numbers += 1 }
        }
        return rows > 1 && wide > 0 && numbers < rows
    }

    /// Whether the commas may well be those of one number, as in 1,50 or 1,000,000.
    private static func isNumber(_ row: Row) -> Bool {
        guard row.cells.count == row.count, row.cells[0].last?.isNumber == true else { return false }
        let groups = row.cells.dropFirst().map { $0.prefix(while: \.isNumber).count }
        return groups == [groups[0]] ? groups[0] > 0 : groups.allSatisfy { $0 == 3 }
    }
}
