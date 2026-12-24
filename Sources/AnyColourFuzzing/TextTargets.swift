import AnyColourCanvas
import AnyColourCore
import Foundation

/// Formatted text, typed, pasted over and read from files.
@MainActor
enum TextTargets {
    static func text(_ choices: Choices, _: URL) throws {
        var text = try formatted(choices)
        try fits(text, "as read")
        try choices.several(upTo: 16) { _ in
            if choices.below(2) == 0 { choices.format(&text) } else { retype(&text, choices) }
            try fits(text, "after a change")
        }
        _ = Arithmetic.answer(for: choices.several(upTo: 20) { _ in choices.pick(sums) }.joined())
        let pages = choices.several(upTo: 8) { _ in
            choices.pick(["1", "3", "-", "–", ",", ";", " ", "\n", "9999999999"])
        }
        let chosen = PageChoice.some(pages.joined()).pages(of: 1 + choices.below(400)) ?? []
        try require(chosen.count <= PageChoice.limit, "more pages than may be placed")
        let box = TextBox(frame: Rect(x: 0, y: 0, width: choices.pick([200, 17, 60, 900]), height: 80))
        var content = Item.Content.text(box)
        content.richText = text
        try require(content.richText == text, "storing formatted text changed it")
        let board = Board(title: "", items: [Item(content: content)])
        _ = FileTargets.drawn(board)
        if case .text(let stored) = content {
            for y in stride(from: 0.0, through: 80, by: 20) {
                _ = BoardRenderer.checkBox(in: board.items[0], at: Point(x: stored.frame.x + 10, y: y), reach: 22)
            }
        }
    }

    private static let sums = [
        "1", "0", "9", "12.5", ".", "+", "-", "*", "/", "^", "(", ")", "=", "99999999999999999999", "0.0000000001", "−",
    ]

    /// Text with formatting that may not go with it.
    private static func formatted(_ choices: Choices) throws -> RichText {
        var sample = RichText(choices.words() + choices.words(), style: choices.style())
        choices.several(upTo: 5) { _ in choices.format(&sample) }
        guard let formatting = sample.formatting, choices.below(2) == 1 else { return sample }
        let bytes = try choices.damagedFile(JSONEncoder().encode(formatting))
        choices.note(bytes.text)
        guard let read = try? JSONDecoder().decode(TextFormatting.self, from: bytes) else { return sample }
        return RichText(choices.pick([sample.text, choices.words()]), style: sample.style, formatting: read)
    }

    private static func retype(_ text: inout RichText, _ choices: Choices) {
        let units = Array(text.text.utf16)
        let start = choices.below(units.count + 1)
        let end = start + choices.below(units.count - start + 1)
        let new = choices.words()
        let whole =
            String(decoding: units[..<start], as: UTF16.self) + new + String(decoding: units[end...], as: UTF16.self)
        choices.note("“\(text.text)” becomes “\(whole)”")
        text.setText(whole, caret: choices.maybe { start + new.utf16.count })
    }

    /// What `RichText` promises of itself.
    private static func fits(_ text: RichText, _ moment: String) throws {
        var end = 0
        for span in text.spans {
            try require(span.range.lowerBound == end, "formatting has a gap or an overlap \(moment)")
            end = span.range.upperBound
            let index = text.text.utf16.index(text.text.startIndex, offsetBy: min(end, text.length))
            try require(index.samePosition(in: text.text) != nil, "formatting splits a character \(moment)")
        }
        try require(end == text.length, "formatting ends at \(end) of \(text.length) \(moment)")
        let again = RichText(text.text, style: text.style, formatting: text.formatting)
        try require(again == text, "formatting does not settle \(moment)")
        try require(text.numbers.count == text.lineStarts.count, "lines are counted in two ways \(moment)")
    }
}
