import AnyColourCore
import SwiftUI

/// The styles on offer, for a menu.
struct TextStyleItems: MenuContent {
    let model: AppModel
    let apply: (TextStyle) -> Void

    var entries: [MenuEntry] {
        MenuSection {
            for (name, style) in TextStyleBook.builtIn {
                MenuCommand(name) { apply(style) }
            }
        }
        if !model.textStyles.saved.isEmpty {
            MenuSection("My Styles") {
                for saved in model.textStyles.saved {
                    MenuCommand(saved.name) { apply(saved.style) }.keyRule(.never)
                }
            }
        }
    }
}

/// Picks a text style by name, saves the present one and deletes old ones.
struct TextStyleMenu: View {
    let model: AppModel
    /// The style in use.
    let state: Shared<TextStyle>
    let apply: (TextStyle) -> Void
    @State private var naming = false
    @State private var name = ""

    private var title: String {
        guard let style = state.value else { return "Mixed" }
        return model.textStyles.name(of: style) ?? "Custom"
    }

    var body: some View {
        LabeledContent("Text Style") {
            Menu(title) {
                TextStyleItems(model: model, apply: apply)
                Section {
                    Button("Save Style…") { naming = true }
                        .disabled(state.value == nil)
                        .accessibilityIdentifier("saveTextStyle")
                    if !model.textStyles.saved.isEmpty {
                        Menu("Delete Style") {
                            ForEach(model.textStyles.saved) { saved in
                                Button(saved.name, role: .destructive) { model.deleteTextStyle(saved.id) }
                            }
                        }
                    }
                }
            }
            .fixedSize()
            .accessibilityLabel("Text Style")
            .accessibilityValue(title)
            .accessibilityIdentifier("textStyle")
        }
        .alert("Save Text Style", isPresented: $naming) {
            TextField("Name", text: $name)
            Button("Save") {
                if let style = state.value { model.saveTextStyle(style, as: name) }
                name = ""
            }
            Button("Cancel", role: .cancel) { name = "" }
        } message: {
            Text("Use it on any board. A style with the same name is replaced.")
        }
    }
}
