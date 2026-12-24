import AnyColourCore
import SwiftUI

/// Quick actions floating beside the selection.
struct SelectionBar: View {
    let model: AppModel
    let controller: CanvasController
    /// Known once the bar has been laid out; until then it has no place.
    @State private var size: CGSize?
    @AppStorage(DrawingSettings.writingHandKey) private var hand: WritingHand?

    private static let spacing = 4.0
    private var editor: Editor { controller.editor }

    var body: some View {
        if controller.tool == .select, controller.editingItem == nil, !controller.isDragging,
            controller.neatening == nil,
            let frame = controller.selectionWithTitles
        {
            GeometryReader { canvas in
                let centre = place(in: canvas.size, over: frame)
                bar
                    .padding(.horizontal, 8)
                    .background(.regularMaterial, in: Capsule())
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
                    .position(centre ?? .zero)
                    .opacity(centre == nil ? 0 : 1)
                    .allowsHitTesting(centre != nil)
                    .accessibilityHidden(centre == nil)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private func place(in canvas: CGSize, over frame: Rect) -> CGPoint? {
        guard let size else { return nil }
        let viewport = controller.viewport
        let origin = viewport.toView(Point(x: frame.x, y: frame.y))
        let box = CGRect(
            x: origin.x, y: origin.y, width: frame.width * viewport.zoom, height: frame.height * viewport.zoom)
        return SelectionBarPlacement(bar: size, canvas: canvas, hand: hand ?? DrawingSettings.handAtFirst)
            .centre(for: box, rotationHandle: controller.rotationHandle.map { CGPoint(x: $0.x, y: $0.y) })
    }

    private var bar: some View {
        HStack(spacing: Self.spacing) {
            PassageButtons(model: model)
            if let diagram = editor.selectedSequence, editor.board.isEditable(diagram) {
                Button("Edit Sequence Diagram", systemImage: "arrow.left.arrow.right") {
                    controller.askForSequence(in: editor.selectedItems.first?.id ?? diagram.id)
                }
                .accessibilityIdentifier("quickSequence")
            }
            if let item = single { buttons(for: item) }
            Button("Duplicate Selection", systemImage: "plus.square.on.square") { editor.duplicate() }
                .accessibilityIdentifier("quickDuplicate")
            if editor.canTidy { tidyButton }
            if editor.selectedItems.contains(where: { $0.meta.mapPart != nil }) { mapMenu }
            Button("Bring Selection to Front", systemImage: "square.3.layers.3d.top.filled") { editor.bringToFront() }
            Button(locked ? "Unlock Selection" : "Lock Selection", systemImage: locked ? "lock.fill" : "lock.open") {
                editor.setLocked(!locked)
            }
            if editor.selection.count > 1 {
                Button(
                    grouped ? "Ungroup Selection" : "Group Selection",
                    systemImage: grouped ? "rectangle.on.rectangle.slash" : "rectangle.3.group"
                ) {
                    if grouped { editor.ungroup() } else { editor.group() }
                }
            }
            Button("Delete Selection", systemImage: "trash", role: .destructive) { editor.delete() }
                .accessibilityIdentifier("quickDelete")
        }
        .buttonStyle(IconButtonStyle())
    }

    /// What only makes sense for one item.
    @ViewBuilder private func buttons(for item: Item) -> some View {
        if case .sticky(let note) = item.content {
            Button("Add Note Beside", systemImage: "note.text.badge.plus") { controller.addNote(beside: note) }
                .accessibilityIdentifier("quickNote")
        }
        openButton(item)
        TextLinkMenu(controller: controller)
        if Self.canConnect(item.content) {
            Button("Add Connected Shape", systemImage: "arrow.right.square") {
                if item.meta.mapPart == nil {
                    editor.addMindMapChild(of: item.id)
                } else {
                    controller.addConnectedNode(to: item.id)
                }
            }
            .accessibilityIdentifier("quickConnect")
        }
    }

    @ViewBuilder private func openButton(_ item: Item) -> some View {
        if item.isMedia {
            Button("Play or Pause", systemImage: "playpause") { controller.activatedItem = item.id }
                .accessibilityIdentifier("quickPlay")
        }
        if item.plot != nil {
            Button("Edit Graph", systemImage: "function") { controller.askForGraph(in: item.id) }
                .accessibilityIdentifier("quickGraph")
        }
        if case .link = item.content {
            ShowWebPageButton { controller.activatedItem = item.id }.accessibilityIdentifier("quickWebPage")
        }
    }

    private var mapMenu: some View {
        Menu("Knowledge Map", systemImage: "point.3.connected.trianglepath.dotted") {
            MapItems(controller: controller)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityIdentifier("quickMap")
    }

    private var tidyButton: some View {
        Button("Tidy Up", systemImage: "square.grid.2x2") { editor.tidyUp() }
            .accessibilityIdentifier("quickTidy")
    }

    private var single: Item? {
        editor.selection.count == 1 ? editor.selectedItems.first.flatMap { $0.locked ? nil : $0 } : nil
    }

    private static func canConnect(_ content: Item.Content) -> Bool {
        switch content {
        case .shape(let shape): shape.container != true
        case .sticky, .text: true
        default: false
        }
    }

    private var locked: Bool { editor.selectedItems.allSatisfy(\.locked) }

    private var grouped: Bool {
        let groups = Set(editor.selectedItems.map(\.group))
        return groups.count == 1 && groups.first != .some(nil)
    }
}

/// The whole board in miniature, with the visible part marked. Click or drag to move there.
struct Minimap: View {
    let model: AppModel
    let controller: CanvasController
    @State private var picture = MinimapPicture()

    private static let size = CGSize(width: 180, height: 120)

    var body: some View {
        if let visible = model.visibleRect, let content = model.contentBounds,
            // Only worth showing when part of the board is out of sight.
            !(visible.contains(Point(x: content.minX, y: content.minY))
                && visible.contains(Point(x: content.maxX, y: content.maxY)))
        {
            let world = content.union(visible)
            let scale = min(Self.size.width / world.width, Self.size.height / world.height)
            // Plain layers rather than a SwiftUI canvas, which waits for the graphics processor at every step.
            ZStack(alignment: .topLeading) {
                if let items = picture.image(of: controller.editor, world: world, scale: scale) {
                    Image(decorative: items, scale: MinimapPicture.pixelScale).renderingMode(.template)
                        .foregroundStyle(.gray)
                }
                Path(
                    CGRect(
                        x: (visible.x - world.x) * scale, y: (visible.y - world.y) * scale,
                        width: max(1, visible.width * scale), height: max(1, visible.height * scale))
                )
                .stroke(Color.accentColor, lineWidth: 1.5)
            }
            .frame(width: world.width * scale, height: world.height * scale, alignment: .topLeading)
            .clipped()
            .padding(6)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    model.centre(
                        on: Point(
                            x: world.x + (drag.location.x - 6) / scale,
                            y: world.y + (drag.location.y - 6) / scale))
                }
            )
            .padding(8)
            .accessibilityElement()
            .accessibilityLabel("Minimap")
            .accessibilityIdentifier("minimap")
        }
    }
}
