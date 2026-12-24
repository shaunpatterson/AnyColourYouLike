import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Everything about text in the inspector: of the words selected while typing, or else of the selected items.
struct TextSection: View {
    let model: AppModel
    let controller: CanvasController
    let values: SelectionValues

    private var lists: [TextLine.List] {
        // Tables have no checklists.
        let onlyTables = controller.editor.selectedItems.allSatisfy { $0.content.richText == nil }
        return TextLine.List.allCases.filter { !onlyTables || $0.style != nil }
    }

    var body: some View {
        Section("Text") {
            TextStyleMenu(model: model, state: Shared(values.textStyles)) { style in
                controller.setTextStyle { $0 = style }
            }
            letters
            highlight
            SharedPicker("Alignment", values.text(\.alignment), options: TextStyle.Alignment.allCases) {
                $0.rawValue.capitalized
            } set: { alignment in
                controller.editor.setTextStyle { $0.alignment = alignment }
            }
            SharedPicker("List", values.lists, options: lists) {
                TextChoices.name(of: $0)
            } set: {
                controller.setList($0)
            }
            .accessibilityIdentifier("textList")
            dueDate
        }
    }

    @ViewBuilder private var letters: some View {
        SharedPicker("Font", values.text(\.font), options: [nil] + TextChoices.fonts) {
            $0 ?? "System"
        } set: { font in
            controller.setTextStyle { $0.font = font }
        }
        SharedStepper("Size", values.text(\.size), in: TextChoices.sizes, unit: " pt") {
            controller.resizeText(by: $0)
        }
        .accessibilityIdentifier("textSize")
        TextStyleToggles(controller: controller, values: values)
        ColorSwatches("Text Color", values.text(\.color)) { color in controller.setTextStyle { $0.color = color } }
    }

    /// Only for checklists, of which a date is a part.
    @ViewBuilder private var dueDate: some View {
        let boxes = controller.boxesInHand
        if !boxes.isEmpty {
            LabeledContent("Due Date") {
                Menu(name(of: Shared(controller.dues(of: boxes)))) { DueItems(controller: controller, boxes: boxes) }
                    .fixedSize()
                    .accessibilityLabel("Due Date")
                    .accessibilityIdentifier("textDue")
            }
        }
    }

    private func name(of due: Shared<DueDate?>) -> String {
        due.value.map { $0?.words ?? "None" } ?? "Mixed"
    }

    private var highlight: some View {
        LabeledContent("Highlight") {
            Menu(TextChoices.name(ofHighlight: values.text(\.highlight))) {
                HighlightItems(controller: controller, values: values)
            }
            .fixedSize()
            .accessibilityLabel("Highlight")
            .accessibilityIdentifier("textHighlight")
        }
    }
}
