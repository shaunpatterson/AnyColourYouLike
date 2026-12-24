import AnyColourCore
import SwiftUI

/// Keeping what is selected as a shape, and using what was kept.
struct MyShapeItems: MenuContent {
    let board: BoardContext

    private var model: AppModel { board.model }

    var entries: [MenuEntry] {
        MenuCommand("Save to My Shapes…") { Task { await save() } }
            .disabled(board.editor.selection.isEmpty)
            .accessibilityIdentifier("saveShape")
        if !model.myShapes.isEmpty {
            SubMenu("My Shapes") {
                for shape in model.myShapes {
                    MenuCommand(shape.name) { Task { await insert(shape) } }
                        .keyRule(.never)
                        // Two may have the same name.
                        .accessibilityIdentifier("myShape-\(shape.id.uuidString)")
                }
            }
        }
    }

    /// Whether it can be kept is said before anyone has thought of a name for it.
    private func save() async {
        await model.attempt {
            board.panels.namingShape = NewShape(contents: try await model.contentsOfSelection())
        }
    }

    private func insert(_ shape: MyShape) async { await model.attempt { try await model.insert(shape) } }
}

/// Something about to be kept, as it was when the person asked.
struct NewShape {
    private static let suggestionLimit = 40

    let contents: ShapeContents

    /// The first words in it, if there are any.
    var suggestion: String {
        let words = contents.items.lazy.compactMap { MyShape.tidied($0.text) }.first ?? "My Shape"
        return String(words.prefix(Self.suggestionLimit))
    }
}

/// Asks what to call a new shape.
struct ShapeNaming: ViewModifier {
    let model: AppModel
    @Bindable var panels: BoardPanels
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: panels.namingShape == nil) { name = panels.namingShape?.suggestion ?? "" }
            .alert(
                "Save to My Shapes",
                isPresented: Binding(
                    get: { panels.namingShape != nil }, set: { if !$0 { panels.namingShape = nil } }),
                presenting: panels.namingShape
            ) { shape in
                TextField("Name", text: $name).accessibilityIdentifier("shapeName")
                Button("Save") {
                    let chosen = MyShape.tidied(name) ?? shape.suggestion
                    Task { await keep(shape, as: chosen) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Use it on any board. You find it at the top of the Shape Library.")
            }
    }

    private func keep(_ shape: NewShape, as name: String) async {
        await model.attempt { try await model.keepShape(shape.contents, as: name) }
    }
}
