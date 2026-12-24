import Foundation
import Testing

@testable import AnyColourCore

/// A text as typed, where the typing ended, and what should have become of the formatting.
private struct Edit<Result> {
    let new: String
    let caret: Int
    let result: Result

    init(_ new: String, _ caret: Int, _ result: Result) { (self.new, self.caret, self.result) = (new, caret, result) }
}

@Suite
struct RichTextTests {
    @Test func editsBeforeInsideAndAfterAFormattedWordKeepItFormatted() {
        let start = RichText("one two three", bold: "two")
        let edits: [Edit<[String]>] = [
            Edit("zero one two three", 5, ["two"]), Edit("one twwo three", 6, ["twwo"]),
            Edit("one two three four", 18, ["two"]),
            Edit("one twoo three", 8, ["twoo"]), Edit("one xtwo three", 5, ["two"]), Edit("one three", 4, []),
            Edit("one to three", 5, ["to"]), Edit("on three", 2, []), Edit("", 0, []),
        ]
        for edit in edits {
            var typed = start
            typed.setText(edit.new, caret: edit.caret)
            #expect(typed.text == edit.new && typed.bold == edit.result, "\(edit.new)")
        }
    }

    @Test func anEditSplitsARunWhenItLooksDifferent() {
        var text = RichText("one two three", bold: "two")
        text.replace(6..<6, with: "-", format: TextFormat())
        #expect(text.text == "one tw-o three" && text.bold == ["tw", "o"])
        // Taking the plain letter away joins them again.
        text.replace(6..<7, with: "", format: nil)
        #expect(text.bold == ["two"] && text.runs.count == 1)
    }

    @Test func theCursorSaysWhichOfSeveralLikeLettersWasTyped() {
        var text = RichText("aaaa")
        text.restyle(1..<2) { $0.bold = true }
        var before = text
        before.setText("aaaaa", caret: 1)
        #expect(before.runs.map(\.start) == [2])
        text.setText("aaaaa", caret: 5)
        #expect(text.runs.map(\.start) == [1])
    }

    @Test func emojiAndCombiningCharactersAreNeverSplit() {
        let family = "👩‍👩‍👧"
        var text = RichText("a\(family)b", bold: family)
        #expect(text.bold == [family])
        // A skin tone is a change of the last unit only, and an accent joins the letter before it.
        text = RichText("hi 👍🏻!", bold: "👍🏻")
        text.setText("hi 👍🏿!", caret: 7)
        #expect(text.bold == ["👍🏿"])
        text = RichText("cafe now", bold: "cafe")
        text.setText("cafe\u{301} now", caret: 5)
        #expect(text.bold.map { Array($0.unicodeScalars) } == [Array("cafe\u{301}".unicodeScalars)])
        // Both spellings of é are equal as strings, but not as long.
        text.setText("café now", caret: 4)
        #expect(text.length == 8 && text.runs.map(\.length) == [4])
        // Half a character, from a damaged file, counts as all of it or none.
        func healed(_ start: Int, _ length: Int) -> [String] {
            let run = TextRun(start: start, length: length, format: TextFormat(link: "https://a.example"))
            let whole = RichText("a\(family)b", formatting: TextFormatting(runs: [run]))
            return whole.runs.map { whole.words($0.start..<($0.start + $0.length)) }
        }
        #expect(healed(2, 3).isEmpty && healed(0, 3) == ["a\(family)"] && healed(4, 6) == ["b"])
    }

    @Test func rangesThatDoNotFitTheTextAreHarmless() {
        var bold = TextFormat()
        bold.bold = true
        let ranges = [
            (-5, 3), (2, 1_000), (Int.max, Int.max), (Int.min, Int.max), (3, -1), (50, 5), (1, 2), (0, 0),
        ]
        let runs = ranges.map { TextRun(start: $0.0, length: $0.1, format: bold) }
        let lines = [TextLine](repeating: TextLine(list: .checklist, indent: .max, checked: true), count: 40)
        var text = RichText("short\ntext", formatting: TextFormatting(runs: runs, lines: lines))
        #expect(text.spans.map(\.range).reduce(0) { $1.lowerBound == $0 ? $1.upperBound : -1 } == text.length)
        #expect(text.lines.count == 2 && text.line(1).level == TextLine.deepest)
        text.toggleCheck(line: 99)
        text.toggleCheck(line: -1)
        text.setList(.bullet, lines: 7...9)
        text.replace(10..<10, with: "!", format: nil)
        text.restyle(90..<95) { $0.italic = true }
        #expect(text.text == "short\ntext!" && text.checks == [true, true])
        #expect(RichText("", formatting: TextFormatting(runs: runs, lines: lines)).runs.isEmpty)
    }

    @Test func aWholeItemChangeReachesPartsThatDifferAndLeavesTheirOtherDifferences() {
        var text = RichText("one two three", bold: "two")
        text.restyle(text.range(of: "three")) { ($0.color, $0.size) = (.red, 30) }
        text.setLink("https://a.example", in: text.range(of: "one"))
        // Relative sizes stay relative.
        text.restyleAll { $0.size += 3 }
        text.restyleAll { $0.size += 2 }
        #expect(text.styles(in: 0..<text.length).map(\.size) == [22, 22, 22, 22, 35])
        // Bold for everything leaves nothing to say about the bold word, so unbolding unbolds it all.
        text.restyleAll { $0.bold = true }
        #expect(text.bold.joined() == "one two three" && text.style.bold)
        text.restyleAll { $0.bold = false }
        #expect(text.bold.isEmpty && text.words { $0.color == .red } == ["three"])
        // A named style is everything there is to say about looks. Links are not looks.
        text.restyleAll { $0 = TextStyle(size: 34, bold: true) }
        #expect(text.runs.map(\.format) == [TextFormat(link: "https://a.example")])
    }

    @Test func formattingAllTheWordsIsTheItemsOwnStyle() {
        var text = RichText("all", style: TextStyle(alignment: .center))
        text.restyle(0..<3) { $0 = TextStyle(size: 40, alignment: .trailing) }
        #expect(text.style.size == 40 && text.style.alignment == .center && text.formatting == nil)
    }

    @Test func settingsCanBeTakenAwayFromPartOfAnItem() {
        let style = TextStyle(font: "Georgia", underline: true)
        var text = RichText("one two", style: style)
        text.restyleAll { $0.highlight = .yellow }
        text.restyle(0..<3) { ($0.font, $0.underline, $0.highlight) = (nil, nil, nil) }
        #expect(text.words { $0.font == nil && $0.underline != true && $0.highlight == nil } == ["one"])
        #expect(text.words { $0.font == "Georgia" && $0.highlight == .yellow } == [" two"])
    }

    @Test func typingOffTheEndOfALinkIsNotPartOfIt() {
        var text = RichText("see here now")
        text.setLink("https://a.example", in: 4..<8)
        var after = text
        after.setText("see here!! now", caret: 10)
        #expect(after.words(4..<8) == "here" && after.links(in: 8..<10).isEmpty)
        text.setText("see hexre now", caret: 7)
        #expect(text.runs.map(\.length) == [5])
    }

    @Test func aRewriteDoesNotSpreadTheLookOfOneWord() {
        var text = RichText("Bring the red coat today", bold: "red")
        text.setText("Bring your best hat today")
        #expect(text.bold.isEmpty)
        text = RichText("red coat", bold: "red")
        text.setText("blue coat")
        #expect(text.bold == ["blue"])
    }
}

@Suite
struct RichTextLineTests {
    private func checklist(_ text: String, ticked: Int...) -> RichText {
        var rich = RichText(text)
        rich.setList(.checklist, lines: 0...(rich.lineCount - 1))
        for line in ticked { rich.toggleCheck(line: line) }
        return rich
    }

    @Test func ticksFollowTheirLines() {
        let start = checklist("milk\neggs\ntea", ticked: 1)
        #expect(start.checks == [false, true, false])
        let edits: [Edit<[Bool]>] = [
            Edit("milk\nbread\neggs\ntea", 11, [false, false, true, false]),
            Edit("milk\neggs\n\ntea", 10, [false, true, false, false]),
            Edit("milk\n\neggs\ntea", 6, [false, false, true, false]),
            Edit("milk\neg\ngs\ntea", 8, [false, true, false, false]),
            Edit("milk\ntea", 5, [false, false]), Edit("eggs\ntea", 0, [true, false]),
            Edit("milkeggs\ntea", 4, [false, false]),
        ]
        for edit in edits {
            var typed = start
            typed.setText(edit.new, caret: edit.caret)
            #expect(typed.checks == edit.result, "\(edit.new)")
            #expect(typed.lists.allSatisfy { $0 == .checklist }, "new lines go on with the list")
        }
    }

    @Test func numbersStartAgainAfterOtherLinesAndCountEachLevel() {
        var text = RichText("a\nb\nc\nd\ne\nf", style: TextStyle(list: .numbered))
        text.indent(by: 1, lines: 1...2)
        #expect(text.numbers == [1, 1, 2, 2, 3, 4])
        text.setList(.plain, lines: 4...4)
        #expect(text.numbers == [1, 1, 2, 2, nil, 1])
    }

    @Test func aListOfEverythingIsTheItemsOwnWhereOlderCopiesCanReadIt() {
        var text = checklist("a\nb", ticked: 0)
        text.setList(.bullet, lines: 0...1)
        #expect(text.style.list == .bullet && text.formatting == nil)
        text.setList(.checklist, lines: 0...1)
        #expect(text.style.list == .plain && text.lists == [.checklist, .checklist])
    }

    @Test func choosingTheSameListAgainKeepsTheTicks() {
        var text = checklist("a\nb", ticked: 0)
        text.setList(.checklist, lines: 0...1)
        #expect(text.checks == [true, false])
    }

    @Test func selectingUpToALineBreakLeavesTheNextLineAlone() {
        let text = RichText("ab\ncd\nef")
        #expect(text.lines(in: 0..<3) == 0...0 && text.lines(in: 0..<4) == 0...1)
        #expect(text.lines(in: 3..<3) == 1...1 && text.lines(in: 8..<8) == 2...2)
    }

    @Test func indentStopsAtBothEnds() {
        var text = RichText("a")
        text.indent(by: 100, lines: 0...0)
        #expect(text.line(0).level == TextLine.deepest)
        text.indent(by: -100, lines: 0...0)
        #expect(text.formatting == nil)
    }
}
