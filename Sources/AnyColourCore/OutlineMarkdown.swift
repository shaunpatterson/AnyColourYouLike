import Foundation

/// The outline as a nested Markdown list. Where lines lead is said with the item they leave, so that each is said once.
public extension BoardOutline {
    func markdown() -> String {
        var text = "# \(Self.escaped(Substring(FrameTitle.tidied(board.title))))\n\n"
        for row in rows {
            let indent = String(repeating: "  ", count: row.depth)
            guard let item = item(row.id) else {
                text += "\(indent)- Group\n"
                continue
            }
            // Said by the item it leaves.
            if row.kind == .line, row.parent.map({ hasLink($0, by: row.id) }) == true { continue }
            text += Self.entry(words(for: item), indent: indent)
        }
        return text
    }

    private func hasLink(_ item: UUID, by line: UUID) -> Bool { links[item]?.contains { $0.line == line } == true }

    /// What an item says: its first lines, and the lists and tables that go under them.
    private struct Entry {
        var head: [String] = []
        var points: [String] = []
        var table = ""
    }

    private func words(for item: Item) -> Entry {
        var entry = body(of: item)
        if entry.head.isEmpty { entry.head = [item.kindName] }
        if let link = item.meta.link { entry.head[entry.head.count - 1] += " (<\(Self.address(link))>)" }
        let more = item.isConnector ? route(of: item.id) : leaving(item.id)
        if !more.isEmpty { entry.head[entry.head.count - 1] += " — \(Self.escaped(Substring(more)))" }
        return entry
    }

    private func body(of item: Item) -> Entry {
        var entry = Entry()
        switch item.content {
        case .table(let table): entry.table = table.markdown
        case .link(let card):
            let title = Self.escaped(Substring(FrameTitle.tidied(card.title.isEmpty ? card.url : card.title)))
            entry.head = ["[\(title)](<\(Self.address(card.url))>)"]
        case .shape(let shape) where shape.container == true:
            entry.head = ["**\(Self.escaped(Substring(FrameTitle.text(of: item))))**"]
        case .ink, .picture: entry.head = Self.lines(words[item.id] ?? "")
        default:
            guard let rich = item.content.richText, rich.hasLists else {
                entry.head = Self.lines(item.text)
                break
            }
            Self.sort(rich, into: &entry)
        }
        if item.isNote {
            // What is written on it by hand comes after what was typed.
            let written = Self.lines(words[item.id] ?? "")
            if entry.points.isEmpty { entry.head += written } else { entry.points += written }
        }
        return entry
    }

    /// The words before a list are the entry, and what follows goes under it.
    private static func sort(_ rich: RichText, into entry: inout Entry) {
        for (i, words) in rich.lineTexts.enumerated() where !words.isEmpty {
            let line = rich.line(i)
            if line.list == .plain, entry.points.isEmpty {
                entry.head.append(escaped(Substring(words)))
            } else {
                let box = line.list == .checklist ? line.checked == true ? "[x] " : "[ ] " : ""
                entry.points.append(box + escaped(Substring(words)))
            }
        }
    }

    /// Where the lines under an item lead.
    private func leaving(_ id: UUID) -> String {
        connections(of: id) { row($0.line)?.parent == id }
    }

    private static func entry(_ entry: Entry, indent: String) -> String {
        // Two spaces at the end of a line start a new one within the same entry.
        var text = "\(indent)- \(entry.head.joined(separator: "  \n\(indent)  "))\n"
        for point in entry.points { text += "\(indent)  - \(point)\n" }
        if !entry.table.isEmpty {
            let rows = entry.table.split(separator: "\n").map { "\(indent)  \($0)\n" }
            text += "\n\(rows.joined())\n"
        }
        return text
    }

    private static func lines(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).filter { !$0.allSatisfy(\.isWhitespace) }.map(escaped)
    }

    /// Takes away the meaning that Markdown would find in what people typed.
    private static func escaped(_ line: Substring) -> String {
        var result = ""
        for letter in line {
            if "\\`*_[]<|~&".contains(letter) { result.append("\\") }
            result.append(letter)
        }
        let start = result.drop(while: \.isWhitespace)
        let number = start.prefix { $0.isASCII && $0.isNumber }
        if let first = start.first, "#>-+=".contains(first) { return "\\\(start)" }
        if !number.isEmpty, let mark = start.dropFirst(number.count).first, ".)".contains(mark) {
            return "\(number)\\\(start.dropFirst(number.count))"
        }
        return String(start)
    }

    /// An address that cannot end the angle brackets around it.
    private static func address(_ text: String) -> String {
        text.replacing("<", with: "%3C").replacing(">", with: "%3E").filter { !$0.isNewline }
    }
}

private extension RichText {
    var hasLists: Bool { (0..<lineCount).contains { line($0).list != .plain } }
}

extension Table {
    /// Empty when the cells do not fit the rows and columns.
    var markdown: String {
        let (count, overflow) = rows.multipliedReportingOverflow(by: columns)
        guard !overflow, rows > 0, columns > 0, count == cells.count else { return "" }
        var lines = (0..<rows).map { row in
            let cells = (0..<columns).map { column in
                self[row, column].replacing("|", with: "\\|").replacing("\n", with: " ")
            }
            return "| \(cells.joined(separator: " | ")) |"
        }
        lines.insert("|" + String(repeating: " --- |", count: columns), at: 1)
        return lines.joined(separator: "\n")
    }
}
