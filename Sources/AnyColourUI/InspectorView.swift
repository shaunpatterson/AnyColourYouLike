import AnyColourCanvas
import AnyColourCore
import SwiftUI

extension RGBA {
    var color: Color { Color(cgColor: cgColor) }

    /// Extended-range sRGB, like stored colours.
    init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        self.init(
            r: Double(resolved.red), g: Double(resolved.green), b: Double(resolved.blue), a: Double(resolved.opacity))
    }
}

/// Drawing choices that belong to the person, not to a board.
enum DrawingSettings {
    static let pencilDrawsKey = "pencilDraws"
}

struct InspectorView: View {
    let model: AppModel
    @Bindable var controller: CanvasController
    @Binding var fingerDraws: Bool
    @AppStorage(DrawingSettings.pencilDrawsKey) private var pencilDraws = true

    private var editor: Editor { controller.editor }

    var body: some View {
        Form {
            let items = editor.selectedItems
            if items.isEmpty {
                boardSection
                drawingSection
            } else {
                // Nothing here can change a locked item, so do not look as if it could.
                styling(items).disabled(!items.contains(where: editor.board.isEditable))
                Section("Arrange") { ArrangeItems(editor: editor) }
                if items.contains(where: { $0.meta.cell != nil }) {
                    Button("Take Out of Table Cell") { editor.takeOutOfCells() }
                        .accessibilityIdentifier("takeOutOfCell")
                }
                if items.count == 1 { NotesSection(editor: editor, item: items[0]) }
            }
            LayersSection(editor: editor)
        }
        .formStyle(.grouped)
    }

    private var boardSection: some View {
        Section("Board") {
            Toggle(
                "Show Paper Pattern",
                isOn: Binding(get: { editor.board.showsGrid }, set: { editor.setShowsGrid($0) }))
            SharedPicker("Paper", .one(editor.board.paper ?? .dots), options: Paper.allCases) {
                $0.rawValue.capitalized
            } set: {
                editor.setPaper($0)
            }
            ColorSwatches("Canvas Color", .one(editor.board.background)) { editor.setBackground($0) }
            Toggle("Snap to Grid", isOn: $controller.snapsToGrid)
            Toggle("Alignment Guides", isOn: $controller.snapsToItems)
            Button("Clear Votes") { editor.clearVotes() }
                .disabled(!editor.board.items.contains { $0.meta.votes != nil })
        }
    }

    private var drawingSection: some View {
        Section("Drawing") {
            ColorSwatches("Ink Color", .one(controller.inkColor)) { controller.inkColor = $0 }
            ValueSlider(
                title: "Width", text: controller.inkWidth.formatted(.number.precision(.fractionLength(0))) + " pt",
                value: $controller.inkWidth, range: 1...40)
            Toggle("Draw and Hold for Shapes", isOn: $controller.snapsToShapes)
            Toggle("Scratch to Erase", isOn: $controller.scratchesToErase)
                .accessibilityIdentifier("scratchToErase")
            #if os(iOS)
                Toggle(isOn: $pencilDraws) {
                    Text("Always Draw with Apple Pencil")
                    Text("The Pencil draws while Select or Pan is chosen. Fingers still select and move.")
                }
                .accessibilityIdentifier("pencilDraws")
                Toggle("Draw with Finger", isOn: $fingerDraws)
            #endif
        }
    }

    @ViewBuilder private func styling(_ items: [Item]) -> some View {
        let values = SelectionValues(items)
        StyleSection(model: model, editor: editor, values: values)
        if !values.lines.isEmpty { LineSection(editor: editor, values: values) }
        if items.count == 1, case .table(let table) = items[0].content {
            TableSection(editor: editor, id: items[0].id, table: table)
            CellSection(model: model, controller: controller, id: items[0].id, table: table)
        }
        if !values.textStyles.isEmpty { TextSection(model: model, editor: editor, values: values) }
        if values.shapes.count > 1 { combineSection }
        if editor.canBreakApart || editor.canJoin { piecesSection }
        SmartSection(model: model, editor: editor)
        if items.count == 1, case .picture(let picture) = items[0].content {
            PictureSection(editor: editor, id: items[0].id, picture: picture)
            PictureEffectsSection(model: model, editor: editor, item: items[0])
        }
    }

    private var combineSection: some View {
        Section("Combine Shapes") {
            Button("Unite") { editor.combine(.unite) }
            Button("Intersect") { editor.combine(.intersect) }
            Button("Subtract") { editor.combine(.subtract) }
            Button("Exclude") { editor.combine(.exclude) }
        }
    }

    private var piecesSection: some View {
        Section("Pieces") {
            if editor.canBreakApart {
                Button("Break Apart") { editor.breakApart() }.accessibilityIdentifier("breakApart")
            }
            if editor.canJoin {
                Button("Join Drawings") { editor.joinInk() }.accessibilityIdentifier("joinDrawings")
            }
        }
    }
}
