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
    static let palette: [(String, RGBA)] = [
        ("Black", .black), ("White", .white), ("Gray", .gray), ("Red", .red), ("Orange", .orange),
        ("Yellow", .yellow), ("Green", .green), ("Blue", .blue), ("Purple", .purple),
    ]

    var body: some View {
        Form {
            if editor.selection.isEmpty {
                boardSection
                drawingSection
                LayersSection(editor: editor)
            } else {
                selectionSection
                specificSection
                if editor.selectedItems.contains(where: Self.hasText) { textSection }
                SmartSection(model: model, editor: editor)
                AppearanceSection(model: model, editor: editor)
                arrangeSection
                if editor.selectedItems.count == 1, let item = editor.selectedItems.first {
                    if case .picture(let picture) = item.content {
                        PictureSection(editor: editor, id: item.id, picture: picture)
                        PictureEffectsSection(model: model, editor: editor, item: item)
                    }
                    NotesSection(editor: editor, item: item)
                }
                LayersSection(editor: editor)
            }
        }
        .formStyle(.grouped)
    }

    private func swatches(_ label: String, _ action: @escaping (RGBA) -> Void) -> some View {
        VStack(alignment: .leading) {
            Text(label)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 28))]) {
                ForEach(Self.palette, id: \.0) { name, color in
                    Button {
                        action(color)
                    } label: {
                        Circle().fill(color.color).stroke(.secondary).frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(label) \(name)")
                    .accessibilityIdentifier("\(label)-\(name)")
                }
                ColorPicker(
                    "Custom \(label)", selection: Binding(get: { Color.accentColor }, set: { action(RGBA($0)) })
                )
                .labelsHidden()
            }
        }
    }

    private var boardSection: some View {
        Section("Board") {
            Toggle(
                "Dot Grid",
                isOn: Binding(get: { editor.board.showsGrid }, set: { editor.setShowsGrid($0) }))
            Menu("Paper") {
                ForEach(Paper.allCases, id: \.self) { paper in
                    Button(paper.rawValue.capitalized) { editor.setPaper(paper) }
                }
            }
            swatches("Canvas Color") { editor.setBackground($0) }
            Toggle("Snap to Grid", isOn: $controller.snapsToGrid)
            Toggle("Alignment Guides", isOn: $controller.snapsToItems)
            Button("Clear Votes") { editor.clearVotes() }
        }
    }

    private var drawingSection: some View {
        Section("Drawing") {
            swatches("Ink Color") { controller.inkColor = $0 }
            Slider(value: $controller.inkWidth, in: 1...40) { Text("Width") }
            Toggle("Draw and Hold for Shapes", isOn: $controller.snapsToShapes)
            Toggle("Scratch to Erase", isOn: $controller.scratchesToErase)
                .accessibilityIdentifier("scratchToErase")
            Toggle("Draw with Finger", isOn: $fingerDraws)
        }
    }

    private static func hasText(_ item: Item) -> Bool {
        switch item.content {
        case .shape, .sticky, .text, .table: true
        case .ink, .picture, .connector, .link, .file, .board: false
        }
    }

    private var selectionSection: some View {
        Section("Style") {
            swatches("Fill Color") { editor.setColor($0) }
            if editor.selectedItems.contains(where: { if case .shape = $0.content { true } else { false } }) {
                swatches("Outline Color") { editor.setStrokeColor($0) }
                Button("No Outline") { editor.setStrokeColor(nil) }
            }
            Button("Copy Style") { editor.copyStyle() }
            Button("Paste Style") { editor.pasteStyle() }
        }
    }

    private var textSection: some View {
        Section("Text") {
            Button("Larger") { editor.setTextStyle { $0.size = min(96, $0.size + 2) } }
            Button("Smaller") { editor.setTextStyle { $0.size = max(9, $0.size - 2) } }
            Button("Bold") { editor.setTextStyle { $0.bold.toggle() } }.keyboardShortcut("b")
            Button("Italic") { editor.setTextStyle { $0.italic.toggle() } }.keyboardShortcut("i")
            Menu("Alignment") {
                ForEach(TextStyle.Alignment.allCases, id: \.self) { alignment in
                    Button(alignment.rawValue.capitalized) { editor.setTextStyle { $0.alignment = alignment } }
                }
            }
            Menu("List") {
                ForEach(TextStyle.List.allCases, id: \.self) { list in
                    Button(list.rawValue.capitalized) { editor.setTextStyle { $0.list = list } }
                }
            }
        }
    }

    private var arrangeSection: some View {
        Section("Arrange") {
            Button("Bring to Front") { editor.bringToFront() }.accessibilityIdentifier("toFront")
            Button("Send to Back") { editor.sendToBack() }.accessibilityIdentifier("toBack")
            Button("Bring Forward") { editor.bringForward() }.keyboardShortcut("]")
            Button("Send Backward") { editor.sendBackward() }.keyboardShortcut("[")
            Button("Flip Horizontal") { editor.flip(.horizontal) }.accessibilityIdentifier("flipHorizontal")
            Button("Flip Vertical") { editor.flip(.vertical) }
            Button("Lock") { editor.setLocked(true) }.accessibilityIdentifier("lock")
            Button("Unlock") { editor.setLocked(false) }.accessibilityIdentifier("unlock")
            Button("Group") { editor.group() }.keyboardShortcut("g")
            Button("Ungroup") { editor.ungroup() }.keyboardShortcut("g", modifiers: [.command, .shift])
            Menu("Align") {
                Button("Left") { editor.align(.left) }
                Button("Center") { editor.align(.centerX) }
                Button("Right") { editor.align(.right) }
                Button("Top") { editor.align(.top) }
                Button("Middle") { editor.align(.centerY) }
                Button("Bottom") { editor.align(.bottom) }
            }
            Button("Distribute Horizontally") { editor.distribute(.horizontal) }
            Button("Distribute Vertically") { editor.distribute(.vertical) }
            Button("Match Size") { editor.matchSize() }
            Button("Rotate Left") { editor.rotate(by: -.pi / 12) }.accessibilityIdentifier("rotateLeft")
            Button("Rotate Right") { editor.rotate(by: .pi / 12) }.accessibilityIdentifier("rotateRight")
            Button("Reset Rotation") { editor.resetRotation() }
        }
    }

    @ViewBuilder private var specificSection: some View {
        let contents = editor.selectedItems.map(\.content)
        if contents.count(where: { if case .shape = $0 { true } else { false } }) > 1 {
            Section("Combine Shapes") {
                Button("Unite") { editor.combine(.unite) }
                Button("Intersect") { editor.combine(.intersect) }
                Button("Subtract") { editor.combine(.subtract) }
                Button("Exclude") { editor.combine(.exclude) }
            }
        }
        if editor.canBreakApart || editor.canJoin { piecesSection }
        if editor.selectedItems.count == 1, let item = editor.selectedItems.first {
            if case .table(let table) = item.content { tableSection(item.id, table) }
            if case .connector(let connector) = item.content { connectorSection(item.id, connector) }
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

    private func tableSection(_ id: UUID, _ table: AnyColourCore.Table) -> some View {
        func resize(_ rows: Int, _ columns: Int) {
            editor.update(id) { content in
                var next = table
                next.resize(rows: max(1, rows), columns: max(1, columns))
                content = .table(next)
            }
        }
        return Section("Table") {
            Button("Toggle Header Row") {
                editor.update(id) { content in
                    var next = table
                    next.header = table.header == true ? nil : true
                    content = .table(next)
                }
            }
            Button("Add Row") { resize(table.rows + 1, table.columns) }
            Button("Remove Row") { resize(table.rows - 1, table.columns) }
            Button("Add Column") { resize(table.rows, table.columns + 1) }
            Button("Remove Column") { resize(table.rows, table.columns - 1) }
        }
    }

    private func connectorSection(_ id: UUID, _ connector: Connector) -> some View {
        func change(_ body: @escaping (inout Connector) -> Void) {
            editor.update(id) { content in
                var next = connector
                body(&next)
                content = .connector(next)
            }
        }
        return Section("Line") {
            ForEach(Connector.Route.allCases, id: \.self) { route in
                Button(route.rawValue.capitalized) { change { $0.route = route } }
            }
            Button("Toggle Start Arrow") { change { $0.start.arrow.toggle() } }
            Button("Toggle End Arrow") { change { $0.end.arrow.toggle() } }
            Button("Thicker") { change { $0.lineWidth = min(20, $0.lineWidth + 1) } }
            Button("Thinner") { change { $0.lineWidth = max(1, $0.lineWidth - 1) } }
        }
    }
}
