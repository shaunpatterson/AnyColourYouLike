import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Offers something for the loose end of a line just drawn from an item. Closing it leaves the line as it is.
struct ConnectedItemPicker: View {
    let controller: CanvasController
    /// Keeps the popover in place while it closes.
    @State private var last = Point.zero

    private static let columns = 4

    private var offer: Binding<ConnectedItemOffer?> {
        Binding(get: { controller.connectedItemOffer }, set: { if $0 == nil { controller.dismissConnectedItem() } })
    }

    var body: some View {
        let end = controller.connectedItemPoint.map(controller.viewport.toView)
        let place = end ?? last
        Color.clear
            .frame(width: 1, height: 1)
            .popover(item: offer) { _ in
                choices.presentationCompactAdaptation(.popover)
            }
            .position(x: place.x, y: place.y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: end) { _, next in if let next { last = next } }
    }

    private var choices: some View {
        LazyVGrid(
            columns: Array(
                repeating: GridItem(.fixed(HitTarget.side), spacing: HitTarget.spacing), count: Self.columns),
            spacing: HitTarget.spacing
        ) {
            ForEach(ConnectedItem.common, id: \.self) { choice in
                Button {
                    controller.addConnectedItem(choice)
                } label: {
                    Label {
                        Text(Self.name(choice))
                    } icon: {
                        icon(choice)
                    }
                }
                .buttonStyle(IconButtonStyle())
                .help(Self.name(choice))
                .accessibilityIdentifier("connected-\(Self.name(choice))")
            }
        }
        .padding()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Add to End of Line")
        .accessibilityIdentifier("connectedItems")
    }

    private static func name(_ choice: ConnectedItem) -> String {
        switch choice {
        case .shape(let kind): BoardView.name(kind)
        case .sticky: ToolChoice.sticky.title
        case .text: ToolChoice.text.title
        }
    }

    @ViewBuilder private func icon(_ choice: ConnectedItem) -> some View {
        let frame = Rect(x: 0, y: 0, width: 26, height: 20)
        switch choice {
        case .shape(let kind):
            Path(AnyColourCore.Shape(kind: kind, frame: frame).cgPath)
                .stroke(lineWidth: 1.5)
                .frame(width: frame.width, height: frame.height)
        case .sticky: Image(systemName: ToolChoice.sticky.icon).accessibilityHidden(true)
        case .text: Image(systemName: ToolChoice.text.icon).accessibilityHidden(true)
        }
    }
}
