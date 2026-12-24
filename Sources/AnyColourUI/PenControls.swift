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

/// How the eraser is set. Choosing any of it also chooses the eraser.
struct EraserItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        let eraser = board.controller.eraser
        MenuSection {
            MenuCommand("Whole Strokes") { change { $0.takesParts = false } }.ticked(!eraser.takesParts)
                .accessibilityIdentifier("eraseStrokes")
            MenuCommand("Part of a Stroke") { change { $0.takesParts = true } }.ticked(eraser.takesParts)
                .accessibilityIdentifier("eraseParts")
        }
        MenuSection {
            for (width, title) in [(Eraser.Width.small, "Small"), (.medium, "Medium"), (.large, "Large")] {
                MenuCommand(title) { change { $0.width = width } }.ticked(eraser.width == width)
            }
        }
        .disabled(!eraser.takesParts)
        MenuSection {
            MenuCommand("Highlighter Only") { change { $0.onlyMarker.toggle() } }.ticked(eraser.onlyMarker)
                .accessibilityIdentifier("eraseHighlighter")
        }
    }

    private func change(_ body: (inout Eraser) -> Void) {
        body(&board.controller.eraser)
        board.choose(.eraser)
    }
}

/// The pens in the menu bar, the one in hand ticked. Choosing one also chooses the Draw tool.
struct PenItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        let model = board.model
        MenuCommand("Add to Favorites") { model.changeFavoritePens { $0.add(board.controller.pens) } }
            .disabled(!model.favoritePens.canAdd(board.controller.pens))
        for (index, favorite) in model.favoritePens.all.enumerated() {
            MenuCommand("Favorite \(index + 1): \(favorite.title)") { board.controller.pickUp(favorite) }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .control)
                .named("Favorite \(index + 1)")
        }
        MenuSection {
            for kind in PenKind.allCases {
                MenuCommand(kind.title) {
                    board.controller.inkType = kind.rawValue
                    board.choose(.pen)
                }
                .ticked(board.controller.pens.kind == kind)
            }
        }
        SubMenu("Eraser", systemImage: "eraser") { EraserItems(board: board) }
    }
}
