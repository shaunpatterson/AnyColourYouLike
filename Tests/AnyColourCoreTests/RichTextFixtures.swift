import Foundation

@testable import AnyColourCore

extension RichText {
    /// `text` with one part, found by its words, made bold.
    init(_ text: String, bold part: String) {
        self.init(text)
        restyle(range(of: part)) { $0.bold = true }
    }

    /// Types new words over part of the text.
    mutating func replace(_ range: Range<Int>, with new: String, format: TextFormat?) {
        let (before, after) = (words(0..<range.lowerBound), words(range.upperBound..<length))
        setText(before + new + after, caret: range.lowerBound + new.utf16.count, format: format)
    }

    func range(of part: String) -> Range<Int> {
        guard let found = text.range(of: part, options: .literal) else { return 0..<0 }
        return found.lowerBound.utf16Offset(in: text)..<found.upperBound.utf16Offset(in: text)
    }

    /// The words that look as `matches` says.
    func words(where matches: (TextStyle) -> Bool) -> [String] {
        spans.filter { matches($0.format.style(over: style)) }.map { words($0.range) }
    }

    var bold: [String] { words(where: \.bold) }

    /// Tells apart characters that `==` holds to be the same.
    func words(_ range: Range<Int>) -> String {
        String(decoding: Array(text.utf16)[range], as: UTF16.self)
    }

    var lists: [TextLine.List?] { (0..<lineCount).map { line($0).list } }
    var checks: [Bool] { (0..<lineCount).map { line($0).checked == true } }
}
