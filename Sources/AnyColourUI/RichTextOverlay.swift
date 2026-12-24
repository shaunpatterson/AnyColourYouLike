import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// How an item's text is shown while it is typed: as big as on the canvas, and as light in Dark Mode.
struct TextLook {
    /// Smaller letters than this cannot be typed comfortably, however far out the board is zoomed.
    private static let smallest = 11.0

    let scale: Double
    let darkens: Bool
    /// What the text is on; `nil` is the canvas.
    let ground: RGBA?

    init(_ item: Item, zoom: Double, dark: Bool) {
        let size = item.content.richText?.style.size ?? Self.smallest
        scale = max(zoom, Self.smallest / max(size, 1))
        ground =
            switch item.content {
            case .shape(let shape): shape.fill
            case .sticky(let note): note.color
            default: nil
            }
        darkens = dark && ground == nil
    }

    func apply(_ style: inout TextStyle) {
        if darkens, style.highlight == nil { style.color = BoardRenderer.adapted(style.color) }
    }
}

/// The words of an item, edited where they are, with the formatting bar beside them.
struct RichTextOverlay: View {
    let controller: CanvasController
    let session: TextSession
    let panels: BoardPanels
    @Environment(\.colorScheme) private var colorScheme
    @State private var barSize: CGSize?
    @State private var address = ""
    @State private var badLink = false

    /// Room for a few letters, even in the smallest of items.
    private static let minimumWidth = 40.0

    var body: some View {
        if let item = controller.editor.item(session.item) {
            let dark = controller.editor.board.isDark(inDarkMode: colorScheme == .dark)
            let look = TextLook(item, zoom: controller.viewport.zoom, dark: dark)
            let origin = controller.viewport.toView(Point(x: item.frame.x, y: item.frame.y))
            let box = CGRect(
                x: origin.x, y: origin.y, width: item.frame.width * look.scale, height: item.frame.height * look.scale)
            GeometryReader { canvas in
                text(of: item, look: look, in: box)
                bar(beside: box, on: canvas.size)
            }
            .clipped()
            .alert("Add Link", isPresented: Bindable(panels).linkingText) {
                linkQuestion
            } message: {
                Text("The selected words will link to this web address.")
            }
            .alert("That is not a web address.", isPresented: $badLink) { Button("OK") {} }
        }
    }

    private func text(of item: Item, look: TextLook, in box: CGRect) -> some View {
        var shown = session.content
        shown.restyleAll(look.apply)
        var typing = session.typingStyle
        look.apply(&typing)
        let inset = BoardRenderer.textInset * look.scale
        let canvas = look.darkens ? BoardRenderer.darkBackground : controller.editor.board.background
        let ground = look.ground ?? canvas
        let magnified = look.scale > controller.viewport.zoom
        let centred = item.content.centresText
        let height = max(0, box.height - 2 * inset)
        let width = max(Self.minimumWidth, box.width - 2 * inset)
        return RichTextView(
            session: session, shown: shown, typing: typing, scale: look.scale, across: width / look.scale,
            minimumHeight: centred ? 0 : height
        ) {
            controller.editingItem = nil
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width)
        .frame(height: height, alignment: centred ? .center : .top)
        .padding(inset)
        // Words bigger than the item they belong to would be lost against the rest of the board.
        .background { if magnified { RoundedRectangle(cornerRadius: inset).fill(ground.color).shadow(radius: 4) } }
        .offset(x: box.minX, y: box.minY)
    }

    private func bar(beside box: CGRect, on canvas: CGSize) -> some View {
        let placement = SelectionBarPlacement(bar: barSize ?? .zero, canvas: canvas)
        let handle = controller.rotationHandle.map { CGPoint(x: $0.x, y: $0.y) }
        let centre = barSize == nil ? nil : placement.centre(for: box, rotationHandle: handle)
        return TextFormatBar(controller: controller, panels: panels)
            .padding(.horizontal, 8)
            .background(.regularMaterial, in: Capsule())
            .onGeometryChange(for: CGSize.self, of: \.size) { barSize = $0 }
            .frame(maxWidth: max(0, canvas.width - 2 * SelectionBarPlacement.margin))
            .position(centre ?? CGPoint(x: canvas.width / 2, y: canvas.height / 2))
            .opacity(centre == nil ? 0 : 1)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    @ViewBuilder private var linkQuestion: some View {
        TextField("Web address", text: $address)
        Button("Add") {
            badLink = !session.setLink(address)
            address = ""
        }
        if !session.links.isEmpty {
            Button("Remove Link", role: .destructive) { _ = session.setLink("") }
        }
        Button("Cancel", role: .cancel) { address = "" }
    }
}
