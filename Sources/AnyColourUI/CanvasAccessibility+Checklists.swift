import AnyColourCanvas
import AnyColourCore

/// Checklists as VoiceOver meets them.
extension CanvasElement {
    /// More actions than this are no quicker than opening the text.
    private static let tickLimit = 20

    private struct Box {
        let line: Int
        let words: String
        let checked: Bool
        let due: DueDate?

        var state: String {
            [checked ? "checked" : "not checked", due.map { "due \($0.words)" }].compactMap(\.self)
                .joined(separator: ", ")
        }
    }

    private static func boxes(of item: Item) -> [Box] {
        guard let rich = item.content.richText, rich.formatting != nil else { return [] }
        return rich.lineTexts.enumerated().compactMap { index, words in
            let line = rich.line(index)
            guard line.list == .checklist else { return nil }
            return Box(line: index, words: words, checked: line.checked == true, due: line.due)
        }
    }

    /// The item's words line by line, each checklist line with its state.
    static func lines(of item: Item) -> [String] {
        let boxes = boxes(of: item)
        guard !boxes.isEmpty, var lines = item.content.richText?.lineTexts else {
            return item.text.split(whereSeparator: \.isNewline).map(String.init)
        }
        for box in boxes { lines[box.line] += ", \(box.state)" }
        return lines.filter { !$0.isEmpty }
    }

    static func ticks(of item: Item) -> [Action] {
        let boxes = boxes(of: item).prefix(tickLimit)
        return boxes.map { .tick(line: $0.line, name: "\($0.checked ? "Uncheck" : "Check") \($0.words)") }
            + boxes.map { .date(line: $0.line, name: "Choose due date of \($0.words)") }
    }
}
