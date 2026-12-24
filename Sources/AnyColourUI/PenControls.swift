import AnyColourCore
import SwiftUI

extension PenKind {
    var title: String {
        switch self {
        case .pen: "Pen"
        case .monoline: "Monoline"
        case .pencil: "Pencil"
        case .marker: "Marker"
        case .fountainPen: "Fountain Pen"
        case .crayon: "Crayon"
        case .watercolor: "Watercolor"
        }
    }
}

/// Which pen is in hand, and its colour, thickness and opacity. On iPad the system's own picker has the pens.
struct PenControls: View {
    @Bindable var controller: CanvasController

    #if os(iOS)
        private let widths = 1.0...40
    #else
        private var widths: ClosedRange<Double> { (controller.pens.kind ?? .pen).widths }
    #endif

    var body: some View {
        #if os(macOS)
            SharedPicker(
                "Pen", .one(controller.pens.kind ?? .pen), options: PenKind.allCases, name: \.title
            ) { controller.inkType = $0.rawValue }
            .accessibilityIdentifier("penKind")
        #endif
        ColorSwatches("Ink Color", .one(controller.inkColor)) { controller.inkColor = $0 }
            #if os(macOS)
                .withoutOpacity()
            #endif
        ValueSlider(
            title: "Width", text: controller.inkWidth.formatted(.number.precision(.fractionLength(0...1))) + " pt",
            value: $controller.inkWidth, range: widths
        )
        .accessibilityIdentifier("inkWidth")
        #if os(macOS)
            ValueSlider(
                title: "Ink Opacity", text: ValueSlider.percent(controller.inkOpacity),
                value: $controller.inkOpacity, range: 0.1...1
            )
            .accessibilityIdentifier("inkOpacity")
        #endif
    }
}

/// The pens in the menu bar, the one in hand ticked. Choosing one also chooses the Draw tool.
struct PenItems: View {
    let board: BoardContext

    var body: some View {
        let model = board.model
        Button("Add to Favorites") { model.changeFavoritePens { $0.add(board.controller.pens) } }
            .disabled(!model.favoritePens.canAdd(board.controller.pens))
        ForEach(Array(model.favoritePens.all.enumerated()), id: \.element.id) { index, favorite in
            Button("Favorite \(index + 1): \(favorite.title)") { board.controller.pickUp(favorite) }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .control)
        }
        Divider()
        ForEach(PenKind.allCases, id: \.self) { kind in
            Toggle(
                kind.title,
                isOn: Binding(
                    get: { board.controller.pens.kind == kind },
                    set: { _ in
                        board.controller.inkType = kind.rawValue
                        board.choose(.pen)
                    }))
        }
    }
}
