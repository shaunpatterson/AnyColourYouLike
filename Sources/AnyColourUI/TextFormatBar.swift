import AnyColourCore
import SwiftUI

/// Formatting for the words being typed, beside the item. All of it is in the Format menu too.
struct TextFormatBar: View {
    let controller: CanvasController
    let panels: BoardPanels

    private static let spacing = 4.0

    var body: some View {
        let values = SelectionValues(controller)
        HStack(spacing: Self.spacing) {
            // Too narrow a canvas scrolls the choices; Done stays in sight.
            ViewThatFits(in: .horizontal) {
                choices(values)
                ScrollView(.horizontal) { choices(values) }.scrollIndicators(.hidden)
            }
            Button("Done") { controller.editingItem = nil }
                .buttonStyle(.borderless)
                .fontWeight(.semibold)
                .hitTarget()
                .fixedSize()
                .accessibilityIdentifier("textDone")
        }
    }

    private func choices(_ values: SelectionValues) -> some View {
        HStack(spacing: Self.spacing) {
            toggle("Bold", "bold", values.text(\.bold)) { $0.bold = $1 }
            toggle("Italic", "italic", values.text(\.italic)) { $0.italic = $1 }
            toggle("Underline", "underline", values.text { $0.underline == true }) { $0.underline = $1 ? true : nil }
            toggle("Strikethrough", "strikethrough", values.text { $0.strikethrough == true }) {
                $0.strikethrough = $1 ? true : nil
            }
            menu("Font and Size", "textformat.size") {
                SizeItems(controller: controller, values: values)
                Divider()
                Menu("Font") { FontItems(controller: controller, values: values) }
            }
            menu("Text Color", "paintpalette") { TextColorItems(controller: controller, values: values) }
            menu("Highlight", "highlighter") { HighlightItems(controller: controller, values: values) }
            menu("List", "checklist") { ListItems(controller: controller, values: values) }
            Button("Add Link…", systemImage: "link") { panels.linkingText = true }
                .buttonStyle(IconButtonStyle(selected: controller.typing?.links.isEmpty == false))
                .disabled(controller.typing?.canLink != true)
                .help("Add Link")
                .accessibilityLabel("Add Link")
                .accessibilityIdentifier("format-Link")
        }
        .fixedSize()
    }

    private func toggle(
        _ title: String, _ icon: String, _ state: Shared<Bool>, set: @escaping (inout TextStyle, Bool) -> Void
    ) -> some View {
        let on = state.value == true
        return Button(title, systemImage: icon) { controller.setTextStyle { set(&$0, !on) } }
            .buttonStyle(IconButtonStyle(selected: on))
            .help(title)
            .accessibilityAddTraits(on ? .isSelected : [])
            .accessibilityIdentifier("format-\(title)")
    }

    private func menu(_ title: String, _ icon: String, @ViewBuilder items: () -> some View) -> some View {
        Menu(title, systemImage: icon, content: items)
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(IconButtonStyle())
            .fixedSize()
            .help(title)
            .accessibilityIdentifier("format-\(title)")
    }
}
