import Foundation

public extension Editor {
    /// Changes the words of an item together with their formatting.
    func updateText(of id: UUID, _ body: (inout RichText) -> Void) {
        update(id) { content in
            guard var rich = content.richText else { return }
            body(&rich)
            content.richText = rich
        }
    }

    /// Ticks one line of a checklist, or takes its tick away.
    func toggleCheck(line: Int, of id: UUID) { updateText(of: id) { $0.toggleCheck(line: line) } }

    /// Makes every line of the selected items a list of some kind. Tables have no checklists.
    func setList(_ list: TextLine.List) {
        updateSelectedText {
            $0.setList(list, lines: 0...max(0, $0.lineCount - 1))
        } table: { table in
            if let kind = list.style { table.restyleAllText { $0.list = kind } }
        }
    }

    func indentText(by levels: Int) {
        updateSelectedText {
            $0.indent(by: levels, lines: 0...max(0, $0.lineCount - 1))
        } table: { _ in
        }
    }

    private func updateSelectedText(_ body: (inout RichText) -> Void, table: (inout Table) -> Void) {
        updateSelected { item in
            if case .table(var cells) = item.content {
                table(&cells)
                item.content = .table(cells)
            } else if var rich = item.content.richText {
                body(&rich)
                item.content.richText = rich
            }
        }
    }
}
