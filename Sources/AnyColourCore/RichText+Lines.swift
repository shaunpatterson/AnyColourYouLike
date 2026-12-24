import Foundation

public extension RichText {
    // MARK: Lines

    /// Where each line starts. There is always at least one.
    var lineStarts: [Int] {
        [0] + text.utf16.enumerated().lazy.filter { $0.element == Self.lineBreak }.map { $0.offset + 1 }
    }

    internal var lineCount: Int { 1 + text.utf8.count { $0 == UInt8(ascii: "\n") } }

    /// The lines part of the text touches. One selected up to its break does not take in the next.
    func lines(in range: Range<Int>) -> ClosedRange<Int> {
        let starts = lineStarts
        let first = max(1, starts.count { $0 <= range.lowerBound }) - 1
        let last = starts.count { range.isEmpty ? $0 <= range.upperBound : $0 < range.upperBound } - 1
        return first...max(first, last)
    }

    /// The line's formatting, with nothing left to the item's style.
    func line(_ index: Int) -> TextLine {
        var line = lines.indices.contains(index) ? lines[index] : TextLine()
        line.list = line.list ?? TextLine.List(style.list)
        return line
    }

    /// The words of each line, without its break.
    var lineTexts: [String] {
        text.utf16.split(separator: Self.lineBreak, omittingEmptySubsequences: false).map { String(Substring($0)) }
    }

    /// The number shown before each numbered line. Counting starts again after anything else at the same level.
    var numbers: [Int?] {
        var counts = [Int](repeating: 0, count: TextLine.deepest + 1)
        return (0..<lineCount).map { index in
            let line = line(index)
            for deeper in counts.indices where deeper > line.level { counts[deeper] = 0 }
            counts[line.level] = line.list == .numbered ? counts[line.level] + 1 : 0
            return line.list == .numbered ? counts[line.level] : nil
        }
    }

    /// Makes lines a list of some kind. Checklist lines start unticked.
    mutating func setList(_ list: TextLine.List, lines range: ClosedRange<Int>) {
        change(range) { if $0.list != list { ($0.list, $0.checked) = (list, nil) } }
        // Said once for the whole item, as copies of the app that know nothing of lines can read it.
        if range.lowerBound <= 0, range.upperBound >= lineCount - 1 {
            style.list = list.style ?? .plain
            settle()
        }
    }

    /// Moves lines in, or out when `levels` is negative.
    mutating func indent(by levels: Int, lines range: ClosedRange<Int>) {
        change(range) { $0.indent = min(max($0.level + levels, 0), TextLine.deepest) }
    }

    /// Ticks a checklist line, or takes the tick away. Other lines have no box to tick.
    mutating func toggleCheck(line index: Int) {
        guard line(index).list == .checklist else { return }
        change(index...index) { $0.checked = $0.checked != true }
    }

    /// Says when a checklist line is due, or with `nil` that it no longer is. Other lines cannot be.
    mutating func setDue(_ due: DueDate?, line index: Int) {
        guard line(index).list == .checklist else { return }
        change(index...index) { $0.due = due }
    }

    private mutating func change(_ range: ClosedRange<Int>, _ body: (inout TextLine) -> Void) {
        let last = lineCount - 1
        guard range.lowerBound >= 0, range.lowerBound <= last else { return }
        fill(to: last)
        for index in range.lowerBound...min(range.upperBound, last) {
            var line = line(index)
            body(&line)
            lines[index] = line
        }
        settle()
    }

    private mutating func fill(to index: Int) {
        if index >= lines.count {
            lines += Array(repeating: TextLine(), count: index + 1 - lines.count)
        }
    }

    /// Moves line formats along with an edit of the text, which has yet to be made.
    internal mutating func spliceLines(_ range: Range<Int>, with new: String) {
        let units = text.utf16
        let from = units.index(text.startIndex, offsetBy: range.lowerBound)
        let removed = units[from..<units.index(from, offsetBy: range.count)].count { $0 == Self.lineBreak }
        let added = new.utf16.count { $0 == Self.lineBreak }
        guard !lines.isEmpty, removed + added > 0 else { return }
        let first = units[..<from].count { $0 == Self.lineBreak }
        fill(to: first + removed)
        let atStart = range.lowerBound == 0 || unit(at: range.lowerBound - 1) == Self.lineBreak
        // Whole lines taken out: what follows them keeps its own look.
        if atStart, new.isEmpty {
            lines.removeSubrange(first..<(first + removed))
            return
        }
        // Two lines made into one are due when the first was, or else when the second was if any of it is left.
        let isLeft = range.upperBound < length && unit(at: range.upperBound) != Self.lineBreak
        let due = lines[first].due ?? (isLeft ? lines[first + removed].due : nil)
        lines.removeSubrange((first + 1)..<(first + 1 + removed))
        lines[first].due = due
        // A new line continues the list, with nothing ticked on it yet and no date.
        var fresh = lines[first]
        (fresh.checked, fresh.due) = (nil, nil)
        let before = atStart && range.isEmpty && new.utf16.last == Self.lineBreak
        lines.insert(contentsOf: Array(repeating: fresh, count: added), at: before ? first : first + 1)
    }
}
