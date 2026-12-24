import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Crop and mask of the selected picture.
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
                ValueSlider(
                    title: "Crop \(edge.rawValue)", text: ValueSlider.percent(inset(edge).wrappedValue),
                    value: inset(edge), range: 0...0.45
                ) { editing in
                    if editing { editor.beginTransaction() } else { editor.endTransaction() }
                }
            }
            Button("Reset Crop") { editor.crop(id, to: Rect(x: 0, y: 0, width: 1, height: 1)) }
            SharedPicker("Mask", .one(picture.mask), options: [nil] + Self.masks) {
                $0?.name ?? "None"
            } set: { mask in
                editor.setPicture { $0.mask = mask }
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
                .buttonStyle(IconButtonStyle())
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
        let active = editor.selection.isEmpty && editor.activeLayer == id
        return Button {
            if editor.selection.isEmpty { editor.activeLayer = id } else { editor.moveSelection(toLayer: id) }
        } label: {
            HStack {
                Text(title)
                Spacer()
                if active { Image(systemName: "checkmark").accessibilityHidden(true) }
            }
            .hitTarget()
        }
        .buttonStyle(.borderless)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// Turning handwriting into text, answering sums and growing mind maps.
struct SmartSection: View {
    let model: AppModel
    let editor: Editor

    private var hasInk: Bool {
        editor.selectedItems.contains { if case .ink = $0.content { true } else { false } }
    }

    /// A node of a knowledge map leads to another node, and anything else to a box of a mind map.
    private func addChild(to id: UUID) {
        if editor.item(id)?.meta.mapPart == nil {
            editor.addMindMapChild(of: id)
        } else {
            model.controller?.addConnectedNode(to: id)
        }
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
                    NeatenButton(controller: model.controller)
                }
                if editor.canFill {
                    Menu("Fill") {
                        ForEach(ColorSwatches.palette, id: \.name) { name, color in
                            Button(name) { editor.fill(color) }
                        }
                    }
                    .accessibilityIdentifier("fillDrawing")
                }
                if !editor.selectedItems.contains(where: { $0.plot != nil }) {
                    Button("Solve Sum") { Task { await model.solveSelection() } }
                    Button("Graph It") { Task { await model.graphSelection() } }.accessibilityIdentifier("graphIt")
                }
                if let topic {
                    Button("Add Child Topic") { addChild(to: topic) }
                        .keyboardShortcut(for: .addChild)
                        .accessibilityIdentifier("addChild")
                    Button("Add Sibling Topic") { editor.addMindMapSibling(of: topic) }
                        .keyboardShortcut(for: .addSibling)
                    Button("Tidy Mind Map") { editor.tidyMindMap(from: topic) }
                }
            }
        }
    }
}
