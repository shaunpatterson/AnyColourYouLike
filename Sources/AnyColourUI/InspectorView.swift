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

struct InspectorView: View {
    let model: AppModel
    @Bindable var controller: CanvasController
    @Binding var fingerDraws: Bool

    private var editor: Editor { controller.editor }

    var body: some View {
        Form {
            let items = editor.selectedItems
            if items.isEmpty {
                boardSection
                drawingSection
            } else {
                if items.count == 1, items[0].isContainer {
                    FrameSection(model: model, editor: editor, item: items[0])
                }
                if items.count == 1, let shape = items[0].plot {
                    GraphSection(controller: controller, item: items[0], shape: shape)
                }
                if items.contains(where: { $0.meta.mapPart != nil }) { MapSection(controller: controller) }
                if let diagram = editor.selectedSequence {
                    SequenceSection(controller: controller, frame: diagram)
                }
                // Nothing here can change a locked item, so do not look as if it could.
                styling(items).disabled(!items.contains(where: editor.board.isEditable))
                SizeSection(editor: editor, items: items).disabled(!items.contains(where: editor.board.isEditable))
                    .id(editor.selection)
                Section("Arrange") { ArrangeItems(editor: editor) }
                if items.contains(where: { $0.meta.cell != nil }) {
                    Button("Take Out of Table Cell") { editor.takeOutOfCells() }
                        .accessibilityIdentifier("takeOutOfCell")
                }
                if items.count == 1, case .link = items[0].content {
                    ShowWebPageButton { model.showWebPage(on: items[0].id) }.accessibilityIdentifier("showWebPage")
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
            if editor.board.background == .white {
                SharedPicker("Appearance", .one(editor.board.appearance), options: [nil, .light, .dark]) {
                    switch $0 {
                    case .light: "Always Light"
                    case .dark: "Always Dark"
                    case nil: "Automatic"
                    }
                } set: {
                    editor.setAppearance($0)
                }
                .accessibilityIdentifier("boardAppearance")
            }
            ScaleSettings(editor: editor)
            Toggle("Snap to Grid", isOn: $controller.snapsToGrid)
            Toggle("Alignment Guides", isOn: $controller.snapsToItems)
            Button("Clear Votes") { editor.clearVotes() }
                .disabled(!editor.board.items.contains { $0.meta.votes != nil })
        }
    }

    private var drawingSection: some View {
        Section("Drawing") {
            AllToolsItem()
            PenControls(controller: controller)
            Toggle("Draw and Hold for Shapes", isOn: $controller.snapsToShapes)
            Toggle("Scratch to Erase", isOn: $controller.scratchesToErase)
                .accessibilityIdentifier("scratchToErase")
            #if os(iOS)
                TouchSettingsRows(fingerDraws: $fingerDraws)
            #endif
        }
    }

    @ViewBuilder private func styling(_ items: [Item]) -> some View {
        let values = SelectionValues(controller)
        StyleSection(model: model, editor: editor, values: values)
        CoverSection(editor: editor)
        if !values.lines.isEmpty { LineSection(editor: editor, values: values) }
        if items.count == 1, case .table(let table) = items[0].content {
            TableSection(editor: editor, id: items[0].id, table: table)
            CellSection(model: model, controller: controller, id: items[0].id, table: table)
        }
        if !values.textStyles.isEmpty { TextSection(model: model, controller: controller, values: values) }
        if values.shapes.count(where: { $0.container != true && $0.graph == nil }) > 1 { combineSection }
        if editor.canBreakApart || editor.canJoin { piecesSection }
        SmartSection(model: model, editor: editor)
        if items.count == 1, case .picture(let picture) = items[0].content {
            PictureSection(editor: editor, id: items[0].id, picture: picture)
            Section("Scale") { PictureScaleItems(model: model, controller: controller) }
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
