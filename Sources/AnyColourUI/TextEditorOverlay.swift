import AnyColourCore
import SwiftUI

/// A field placed over the item being edited.
struct TextEditorOverlay: View {
    let controller: CanvasController
    let item: Item
    @State private var text = ""
    @State private var cell = 0
    @FocusState private var focused: Bool

    var body: some View {
        let frame = item.frame
        let origin = controller.viewport.toView(Point(x: frame.x, y: frame.y))
        let zoom = controller.viewport.zoom
        VStack(alignment: .leading, spacing: 4) {
            if case .table(let table) = item.content {
                Picker("Cell", selection: $cell) {
                    ForEach(table.cells.indices, id: \.self) { i in
                        Text("Row \(i / table.columns + 1), column \(i % table.columns + 1)").tag(i)
                    }
                }
                .onChange(of: cell) { text = table.cells[cell] }
            }
            TextField("Text", text: $text, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .accessibilityIdentifier("textEditor")
                .onChange(of: text) { controller.editor.setText(text, of: item.id, cell: cell) }
            Button("Done") { controller.editingItem = nil }
                .accessibilityIdentifier("textDone")
        }
        .frame(width: max(180, frame.width * zoom))
        .offset(x: origin.x, y: origin.y)
        .onAppear {
            if case .table(let table) = item.content {
                text = table.cells.first ?? ""
            } else if case .link(let link) = item.content {
                text = link.title
            } else if case .connector(let line) = item.content {
                text = line.label ?? ""
            } else {
                text = item.text
            }
            focused = true
            controller.editor.beginTransaction()
        }
        .onDisappear { controller.editor.endTransaction() }
    }
}
