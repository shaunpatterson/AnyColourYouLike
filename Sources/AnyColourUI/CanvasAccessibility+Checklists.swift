import AnyColourCore

/// Checklists as VoiceOver meets them.
extension CanvasElement {
    /// More actions than this are no quicker than opening the text.
    private static let tickLimit = 20

    private struct Box {
        let line: Int
        let words: String
        let checked: Bool
    }

    private static func boxes(of item: Item) -> [Box] {
        guard let rich = item.content.richText, rich.formatting != nil else { return [] }
        return rich.lineTexts.enumerated().compactMap { index, words in
            let line = rich.line(index)
            return line.list == .checklist ? Box(line: index, words: words, checked: line.checked == true) : nil
        }
    }

    /// The item's words line by line, each checklist line with its state.
    static func lines(of item: Item) -> [String] {
        let boxes = boxes(of: item)
        guard !boxes.isEmpty, var lines = item.content.richText?.lineTexts else {
            return item.text.split(whereSeparator: \.isNewline).map(String.init)
        }
        for box in boxes { lines[box.line] += box.checked ? ", checked" : ", not checked" }
        return lines.filter { !$0.isEmpty }
    }

    static func ticks(of item: Item) -> [Action] {
        boxes(of: item).compactMap(\.self).prefix(tickLimit).map { box in
            .tick(line: box.line, name: "\(box.checked ? "Uncheck" : "Check") \(box.words)")
        }
    }
}
