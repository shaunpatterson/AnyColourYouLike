import AnyColourCore
import SwiftUI

/// A field placed over an item with plain words: a table cell, a line's label, or the title of a card or a frame.
struct TextEditorOverlay: View {
    let controller: CanvasController
    let item: Item
    @State private var text = ""
    @State private var cell = 0
    @State private var selection: TextSelection?
    @FocusState private var focused: Bool

    /// Return moves along the row, then down; after the last cell it finishes.
    private func nextCell() {
        if isLabel { finishLabel() }
        guard case .table(let table) = item.content else { return }
        if cell + 1 < table.cells.count { cell += 1 } else { controller.editingItem = nil }
    }

    /// Return may come before SwiftUI has said that the last letters were typed.
    private func finishLabel() {
        // Without the line break that asked for this, but with any that were there.
        let hadBreak = item.text.contains(where: \.isNewline)
        controller.type(!hasNewBreak ? text : hadBreak ? item.text : text.filter { !$0.isNewline }, cell: 0)
        controller.finishLabel()
    }

    private var hasNewBreak: Bool { text.count(where: \.isNewline) > item.text.count(where: \.isNewline) }

    private var isLabel: Bool { controller.isLabelling }

    /// The item, or the cell of it being typed into.
    private var place: Rect {
        if isLabel, case .connector(let line) = item.content {
            // On the line, where the words will be.
            let (middle, unit) = (line.middle, controller.unit)
            return Rect(x: middle.x - 90 * unit, y: middle.y - 14 * unit, width: 0, height: 0)
        }
        if item.isContainer { return FrameTitle.field(for: item, unit: controller.unit) }
        guard case .table(let table) = item.content, table.cells.indices.contains(cell) else { return item.frame }
        return TableGrid(table).frame(row: cell / table.columns, column: cell % table.columns)
    }

    private var field: some View {
        TextField(
            isLabel ? "Words on the Line" : "Text", text: $text, selection: $selection,
            prompt: isLabel ? Text("Words on the line") : nil, axis: .vertical
        )
        .textFieldStyle(.roundedBorder)
        .focused($focused)
        .accessibilityIdentifier("textEditor")
        .onChange(of: text) {
            controller.type(text, cell: cell)
            // A title is one line, so Return ends it, also where the field would start a new one.
            if item.isContainer, text.contains(where: \.isNewline) { controller.editingItem = nil }
            if isLabel, hasNewBreak { finishLabel() }
        }
        .onSubmit { nextCell() }
        .onChange(of: controller.wordsForField) { insertWords() }
    }

    /// Puts words from a menu where the cursor is, or at the end if it is nowhere.
    private func insertWords() {
        guard let words = controller.wordsForField else { return }
        controller.wordsForField = nil
        var spot = text.endIndex..<text.endIndex
        if case .selection(let range) = selection?.indices, range.upperBound <= text.endIndex { spot = range }
        text.replaceSubrange(spot, with: words)
        selection = nil
    }

    var body: some View {
        let frame = place
        let origin = controller.viewport.toView(Point(x: frame.x, y: frame.y))
        let zoom = controller.viewport.zoom
        VStack(alignment: .leading, spacing: 4) {
            field
            if case .table(let table) = item.content {
                Picker("Cell", selection: $cell) {
                    ForEach(table.cells.indices, id: \.self) { i in
                        Text("Row \(i / table.columns + 1), column \(i % table.columns + 1)").tag(i)
                    }
                }
                .onChange(of: cell) {
                    text = table.cells[cell]
                    controller.editingCell = cell
                }
            }
            Button("Done") { if isLabel { finishLabel() } else { controller.editingItem = nil } }
                .accessibilityIdentifier("textDone")
        }
        .frame(width: max(180, frame.width * zoom))
        .offset(x: origin.x, y: origin.y)
        .onAppear {
            if case .table(let table) = item.content {
                cell = min(controller.editingCell, table.cells.count - 1)
                text = table.cells[cell]
            } else if case .link(let link) = item.content {
                text = link.title
            } else if case .connector(let line) = item.content {
                text = line.label ?? ""
            } else {
                text = item.text
            }
            focused = true
        }
    }
}
