import Foundation
import Testing

@testable import AnyColourCore

@Suite struct OutlineTests {
    private let editor = Editor(board: Board(title: "Plan"))

    @Test func everyItemAndLineIsListedOnceWhateverTheFileSays() {
        for seed in 1...400 {
            var dice = Dice(seed)
            let board = OutlineBoards.wild(&dice)
            let outline = BoardOutline(board)
            // What is written on a note is some of what the note says.
            let notes = Set(board.visibleItems.filter(\.isNote).map(\.id))
            let written = board.visibleItems.filter { $0.canBeOnNote && $0.meta.container.map(notes.contains) == true }
            let homes = Dictionary(uniqueKeysWithValues: written.map { ($0.id, $0.meta.container ?? $0.id) })
            let shown = board.visibleItems.map(\.id).filter { homes[$0] == nil }
            let listed = outline.rows.filter { $0.kind != .group }.map(\.id)
            #expect(listed.count == shown.count && Set(listed) == Set(shown), "seed \(seed)")
            #expect(Set(outline.rows.map(\.id)).count == outline.rows.count, "seed \(seed)")
            for row in outline.rows {
                let parent = row.parent.flatMap(outline.row)
                #expect(row.depth == (parent?.depth ?? -1) + 1, "seed \(seed)")
            }
            for line in outline.rows where line.kind == .line {
                guard case .connector(let ends) = outline.item(line.id)?.content else { continue }
                let targets = [ends.start.item, ends.end.item].compactMap { id in id.map { homes[$0] ?? $0 } }
                    .filter { outline.row($0).map { $0.kind != .line } == true }
                #expect(targets.isEmpty || line.parent.map(targets.contains) == true, "seed \(seed)")
            }
        }
    }

    @Test func framesGroupsCellsAndLinesAreListedInReadingOrder() {
        let budget = editor.note("Budget", 40, 40)
        let approval = editor.note("Approval", 140, 50)
        let inner = editor.addFrame(tableBox(200, 150, 180, 120))
        editor.note("Inside", 220, 170)
        editor.addFrame(tableBox(0, 0, 400, 300))
        editor.setText("Money", of: editor.board.items.first { $0.isContainer && $0.id != inner }?.id ?? UUID())
        editor.setText("Later", of: inner)
        let pair = [editor.note("Two", 620, 10), editor.note("One", 500, 0)]
        editor.selection = Set(pair)
        editor.group()
        let table = editor.insert(.table(Table(frame: tableBox(0, 500, 200, 80), rows: 1, columns: 2)))
        for (column, id) in [editor.note("Right", 900, 900), editor.note("Left", 800, 900)].enumerated() {
            editor.selection = [id]
            editor.put(in: CellAnchor(table: table, row: 0, column: 1 - column))
        }
        let line = editor.arrow(budget, approval)
        editor.selection = [editor.arrow(nil, nil)]
        editor.move(by: Point(x: 0, y: 400))
        let outline = editor.outline
        #expect(
            outline.drawn == [
                "Money", "  Budget", "    Arrow", "  Approval", "  Later", "    Inside", "Group", "  One", "  Two",
                "Arrow", "Table, 1 rows, 2 columns", "  Left", "  Right",
            ])
        #expect(outline.connections(of: budget) == "leads to Approval")
        #expect(outline.connections(of: approval) == "comes from Budget")
        #expect(outline.route(of: line) == "from Budget to Approval")
        #expect(outline.row(budget).map(outline.spoken) == "Budget, Sticky note, leads to Approval")
        #expect(outline.row(selected: Set(pair))?.kind == .group && outline.row(selected: [pair[0], budget]) == nil)
    }

    @Test func theOrderIsTheOneTidyUpKeeps() {
        for seed in 1...60 {
            var dice = Dice(seed)
            let lived = OutlineBoards.lived(&dice)
            for frame in lived.outline.siblings(in: nil) {
                let before = lived.outline.siblings(in: frame)
                lived.selection = [frame]
                guard lived.canTidy, before.allSatisfy({ lived.unit(ofRow: $0)?.isMovable == true }) else { continue }
                lived.tidyUp()
                #expect(lived.outline.siblings(in: frame) == before, "seed \(seed)")
            }
        }
    }

    @Test func linesSayWhereTheyLead() {
        let hub = editor.note("Hub", 0, 0)
        let ends = (1...7).map { editor.note("N\($0)", Double($0) * 100, 0) }
        for end in ends { editor.arrow(hub, end) }
        #expect(editor.outline.connections(of: hub) == "leads to N1, N2, N3, N4, N5 and 2 more")
        let both = editor.arrow(ends[0], ends[1])
        editor.update(both) { content in
            guard case .connector(var line) = content else { return }
            (line.start.arrow, line.label) = (true, "swap")
            content = .connector(line)
        }
        #expect(editor.outline.connections(of: ends[0]) == "comes from Hub, is connected to N2 (swap)")
        #expect(editor.outline.route(of: both) == "between N1 and N2")
        // Drawn backwards.
        let back = editor.arrow(ends[2], ends[3])
        editor.update(back) { content in
            guard case .connector(var line) = content else { return }
            (line.start.arrow, line.end.arrow) = (true, false)
            content = .connector(line)
        }
        #expect(editor.outline.connections(of: ends[3]) == "leads to N3, comes from Hub")
        #expect(editor.outline.row(back)?.parent == ends[3] && editor.outline.route(of: back) == "from N4 to N3")
        let loose = editor.arrow(ends[4], nil)
        #expect(
            editor.outline.route(of: loose) == "from N5" && editor.outline.connections(of: ends[4]) == "comes from Hub")
    }

    @Test func handwritingGoesByWhatItSays() {
        editor.addStroke(pen([.zero, Point(x: 50, y: 20)]))
        let ink = editor.board.items[0].id
        let note = editor.insert(.sticky(Sticky(frame: tableBox(200, 0, 50, 50), text: " a\n b ")))
        editor.setComment("ask Ann", of: note)
        editor.arrow(note, ink)
        var outline = editor.outline
        #expect(outline.name(of: ink) == "Drawing" && outline.matches("milk").isEmpty)
        outline.words = [ink: "buy milk"]
        #expect(outline.connections(of: note) == "leads to buy milk")
        #expect(outline.matches("MILK").map(\.id) == [ink] && outline.matches("ann").map(\.id) == [note])
        #expect(outline.name(of: note) == "a b")
    }
}
