import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Opacity, lines, shadow and fonts for whatever in the selection has them.
struct AppearanceSection: View {
    let model: AppModel
    let editor: Editor
    @State private var opacity = 1.0

    private var contents: [Item.Content] { editor.selectedItems.map(\.content) }

    private static let fonts = ["Helvetica Neue", "Avenir Next", "Georgia", "Times New Roman", "Menlo", "Noteworthy"]

    var body: some View {
        Section("Appearance") {
            Slider(value: $opacity, in: 0.1...1) {
                Text("Opacity")
            } onEditingChanged: { editing in
                if editing { editor.beginTransaction() } else { editor.endTransaction() }
            }
            .onChange(of: opacity) { editor.setOpacity(opacity) }
            .onAppear { opacity = editor.selectedItems.first?.meta.opacity ?? 1 }
            if contents.contains(where: { if case .shape = $0 { true } else { false } }) {
                dashMenu("Outline Style") { dash in editor.setShapeStyle { $0.dash = dash } }
                Button("Toggle Shadow") { editor.setShapeStyle { $0.shadow = $0.shadow == true ? nil : true } }
                    .accessibilityIdentifier("shadow")
            }
            if contents.contains(where: { if case .connector = $0 { true } else { false } }) {
                dashMenu("Line Style") { dash in editor.setLineStyle { $0.dash = dash } }
            }
            Menu("Font") {
                Button("System") { editor.setTextStyle { $0.font = nil } }
                ForEach(Self.fonts, id: \.self) { family in
                    Button(family) { editor.setTextStyle { $0.font = family } }
                }
            }
            Button("Underline") { editor.setTextStyle { $0.underline = $0.underline == true ? nil : true } }
                .keyboardShortcut("u")
            Menu("Text Color") {
                ForEach(InspectorView.palette, id: \.0) { name, color in
                    Button(name) { editor.setTextStyle { $0.color = color } }
                }
            }
            Button("Set as Default Style") { model.rememberStyle() }
        }
    }

    private func dashMenu(_ title: String, _ apply: @escaping (LineDash?) -> Void) -> some View {
        Menu(title) {
            ForEach(LineDash.allCases, id: \.self) { dash in
                Button(dash.rawValue.capitalized) { apply(dash == .solid ? nil : dash) }
            }
        }
    }
}

struct PictureSection: View {
    let editor: Editor
    let id: UUID
    let picture: AnyColourCore.Picture

    private static let masks: [AnyColourCore.Shape.Kind] = [
        .ellipse, .roundedRectangle, .triangle, .hexagon, .star, .heart,
    ]

    private enum Edge: String, CaseIterable { case left = "Left", top = "Top", right = "Right", bottom = "Bottom" }

    var body: some View {
        Section("Picture") {
            ForEach(Edge.allCases, id: \.self) { edge in
                Slider(value: inset(edge), in: 0...0.45) {
                    Text("Crop \(edge.rawValue)")
                } onEditingChanged: { editing in
                    if editing { editor.beginTransaction() } else { editor.endTransaction() }
                }
            }
            Button("Reset Crop") { editor.crop(id, to: Rect(x: 0, y: 0, width: 1, height: 1)) }
            Menu("Mask") {
                Button("None") { editor.setPicture { $0.mask = nil } }
                ForEach(Self.masks, id: \.self) { kind in
                    Button(BoardView.name(kind)) { editor.setPicture { $0.mask = kind } }
                }
            }
        }
    }

    /// How much is cut from one edge, as a fraction of the source.
    private func inset(_ edge: Edge) -> Binding<Double> {
        let crop = picture.crop
        return Binding {
            switch edge {
            case .left: crop.x
            case .top: crop.y
            case .right: 1 - crop.x - crop.width
            case .bottom: 1 - crop.y - crop.height
            }
        } set: { value in
            var next = crop
            switch edge {
            case .left: (next.x, next.width) = (value, crop.x + crop.width - value)
            case .top: (next.y, next.height) = (value, crop.y + crop.height - value)
            case .right: next.width = 1 - value - crop.x
            case .bottom: next.height = 1 - value - crop.y
            }
            editor.crop(id, to: next)
        }
    }
}

/// Comments, votes and links attached to an item.
struct NotesSection: View {
    let editor: Editor
    let item: Item
    @State private var comment = ""
    @State private var link = ""
    @State private var badLink = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section("Notes") {
            Stepper("Votes: \(item.meta.votes ?? 0)") {
                editor.vote(1)
            } onDecrement: {
                editor.vote(-1)
            }
            .accessibilityIdentifier("votes")
            TextField("Comment", text: $comment, axis: .vertical)
                .onSubmit { editor.setComment(comment, of: item.id) }
            Button("Save Comment") { editor.setComment(comment, of: item.id) }
            TextField("Link", text: $link)
                .onSubmit { badLink = !editor.setLink(link) }
            Button("Save Link") { badLink = !editor.setLink(link) }
            if badLink { Text("That is not a web address.").foregroundStyle(.red) }
            if let url = address.flatMap(WebAddress.url) {
                Button("Open Link") { openURL(url) }
            }
        }
        .onAppear { (comment, link) = (item.meta.comment ?? "", item.meta.link ?? "") }
        .id(item.id)
    }

    private var address: String? {
        if case .link(let card) = item.content { return card.url }
        return item.meta.link
    }
}

struct LayersSection: View {
    let editor: Editor
    @State private var name = ""

    var body: some View {
        Section("Layers") {
            row(nil, "Base Layer")
            ForEach(editor.board.layers.reversed()) { layer in
                HStack {
                    row(layer.id, layer.name)
                    Button(
                        "\(layer.hidden ? "Show" : "Hide") Layer \(layer.name)",
                        systemImage: layer.hidden ? "eye.slash" : "eye"
                    ) { editor.setLayer(layer.id, hidden: !layer.hidden) }
                    Button(
                        "\(layer.locked ? "Unlock" : "Lock") Layer \(layer.name)",
                        systemImage: layer.locked ? "lock" : "lock.open"
                    ) { editor.setLayer(layer.id, locked: !layer.locked) }
                    Button("Delete Layer \(layer.name)", systemImage: "trash") { editor.removeLayer(layer.id) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            }
            TextField("New layer name", text: $name)
            Button("Add Layer") {
                editor.addLayer(named: name.isEmpty ? "Layer \(editor.board.layers.count + 1)" : name)
                name = ""
            }
        }
    }

    /// Choosing a layer moves the selection there, or makes it the layer new items go to.
    private func row(_ id: UUID?, _ title: String) -> some View {
        Button {
            if editor.selection.isEmpty { editor.activeLayer = id } else { editor.moveSelection(toLayer: id) }
        } label: {
            HStack {
                Text(title)
                Spacer()
                if editor.selection.isEmpty, editor.activeLayer == id {
                    Image(systemName: "checkmark").accessibilityLabel("Active")
                }
            }
        }
        .buttonStyle(.borderless)
    }
}

/// Turning handwriting into text, answering sums and growing mind maps.
struct SmartSection: View {
    let model: AppModel
    let editor: Editor

    private var hasInk: Bool {
        editor.selectedItems.contains { if case .ink = $0.content { true } else { false } }
    }

    private var topic: UUID? {
        guard editor.selectedItems.count == 1, let item = editor.selectedItems.first else { return nil }
        switch item.content {
        case .shape, .sticky, .text: return item.id
        default: return nil
        }
    }

    var body: some View {
        if hasInk || topic != nil {
            Section("Smart") {
                if hasInk {
                    Button("Convert to Text") { Task { await model.convertHandwriting() } }
                }
                if editor.canFill {
                    Menu("Fill") {
                        ForEach(InspectorView.palette, id: \.0) { name, color in
                            Button(name) { editor.fill(color) }
                        }
                    }
                    .accessibilityIdentifier("fillDrawing")
                }
                Button("Solve Sum") { Task { await model.solveSelection() } }
                if let topic {
                    Button("Add Child Topic") { editor.addMindMapChild(of: topic) }
                        .keyboardShortcut(.return, modifiers: .command)
                        .accessibilityIdentifier("addChild")
                    Button("Add Sibling Topic") { editor.addMindMapSibling(of: topic) }
                        .keyboardShortcut(.return, modifiers: [.command, .option])
                    Button("Tidy Mind Map") { editor.tidyMindMap(from: topic) }
                }
            }
        }
    }
}
