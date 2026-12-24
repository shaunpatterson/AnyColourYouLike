import Foundation
import Testing

@testable import AnyColourCore

@Suite struct OutlineMarkdownTests {
    private let editor = Editor(board: Board(title: "Plan *B*"))

    private var lines: [String] {
        editor.outline.markdown().split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    @Test func framesNestAndLinesAreText() {
        let budget = editor.note("Budget", 20, 20)
        let approval = editor.note("Approval", 120, 20)
        editor.addFrame(tableBox(0, 0, 400, 300))
        editor.setText("Kick-off", of: editor.selection.first ?? UUID())
        let out = editor.note("Launch", 500, 0)
        let yes = editor.arrow(budget, approval)
        editor.setText("yes", of: yes)
        editor.arrow(approval, out)
        editor.arrow(out, budget)
        editor.arrow(nil, nil)
        editor.selection = [editor.board.items.last?.id ?? UUID()]
        editor.move(by: Point(x: 900, y: 900))
        #expect(
            lines == [
                "# Plan \\*B\\*", "", "- **Kick-off**", "  - Budget — leads to Approval (yes)",
                "  - Approval — leads to Launch", "- Launch — leads to Budget", "- Arrow", "",
            ])
    }

    @Test func everyKindOfItemIsWritten() {
        var y = 0.0
        func add(_ content: (Rect) -> Item.Content) -> UUID {
            y += 200
            return editor.insert(content(tableBox(0, y, 100, 100)))
        }
        let list = add { .sticky(Sticky(frame: $0, text: "Shopping\nmilk\neggs\n\nsoon")) }
        editor.updateText(of: list) { rich in
            rich.setList(.checklist, lines: 1...2)
            rich.toggleCheck(line: 1)
        }
        _ = add { .text(TextBox(frame: $0, text: "1. one\n# two\n- three")) }
        let points = add { .text(TextBox(frame: $0, text: "a\nb")) }
        editor.updateText(of: points) { $0.setList(.bullet, lines: 0...1) }
        _ = add { .link(LinkCard(frame: $0, url: "https://a.org/<x>", title: "A [site]")) }
        _ = add { .link(LinkCard(frame: $0, url: "https://b.org", title: "")) }
        let ink = add { _ in .ink([pen([Point(x: 0, y: y), Point(x: 50, y: y + 30)])]) }
        _ = add { .picture(Picture(frame: $0, asset: "p")) }
        let table = add { frame in
            var table = Table(frame: frame, rows: 2, columns: 2)
            table.cells = ["Who", "When", "Ann", "a|b"]
            return .table(table)
        }
        let held = editor.note("in it", 900, 900)
        editor.put(in: CellAnchor(table: table, row: 1, column: 1))
        editor.setLink("c.org")
        let loose = editor.arrow(held, nil)
        editor.selection = []
        var outline = editor.outline
        outline.words = [ink: "buy <milk>"]
        #expect(outline.row(loose)?.parent == held)
        let written = outline.markdown().split(separator: "\n", omittingEmptySubsequences: false).dropFirst(2)
        #expect(
            Array(written) == [
                "- Shopping", "  - [x] milk", "  - [ ] eggs", "  - soon",
                "- 1\\. one  ", "  \\# two  ", "  \\- three",
                "- Text box", "  - a", "  - b",
                "- [A \\[site\\]](<https://a.org/%3Cx%3E>)", "- [https://b.org](<https://b.org>)",
                "- buy \\<milk>", "- Picture",
                "- Table, 2 rows, 2 columns", "", "  | Who | When |", "  | --- | --- |", "  | Ann | a\\|b |", "",
                "  - in it (<https://c.org>)", "    - Arrow — from in it", "",
            ])
    }

    /// Each item is one entry and each line between two items is said once, whatever the file says.
    @Test func nothingIsLeftOutOfAWildBoard() {
        for seed in 1...100 {
            var dice = Dice(seed)
            let outline = BoardOutline(OutlineBoards.wild(&dice))
            let text = outline.markdown()
            let bullets = text.split(separator: "\n").count { $0.drop { $0 == " " }.hasPrefix("- ") }
            let joined = Set(outline.links.values.joined().map(\.line))
            #expect(bullets == outline.rows.count - joined.count, "seed \(seed)")
            let said = outline.rows.filter { $0.kind != .line }.reduce(0) { sum, row in
                sum + (outline.links[row.id] ?? []).count { outline.row($0.line)?.parent == row.id }
            }
            #expect(said == joined.count, "seed \(seed)")
        }
    }
}
