import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Asks what to draw a graph of, and shows it meanwhile.
struct GraphSheet: View {
    let model: AppModel
    let controller: CanvasController
    @State private var session: GraphSession
    @FocusState private var typing: UUID?
    @Environment(\.dismiss) private var dismiss

    init(model: AppModel, controller: CanvasController, request: GraphRequest) {
        (self.model, self.controller) = (model, controller)
        _session = State(initialValue: GraphSession(request))
    }

    var body: some View {
        NavigationStack {
            Form {
                // First, so that what is wrong with a formula is in sight above the keyboard.
                formulas
                Section {
                    GraphPreview(session: session, board: controller.editor.board)
                } footer: {
                    Text(session.summary).accessibilityIdentifier("graphSummary")
                }
                AxisSection(name: "x", axis: $session.x, shown: session.scale?.x)
                AxisSection(name: "y", axis: $session.y, shown: session.scale?.y)
            }
            .formStyle(.grouped)
            .navigationTitle("Graph")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(session.request.item == nil ? "Add" : "Done") { finish() }
                        .disabled(!session.isReady)
                        .accessibilityIdentifier("graphDone")
                }
            }
        }
        .sheetSize(width: 440, height: 620)
        .onAppear { if let first = session.rows.first, first.isBlank { typing = first.id } }
    }

    private var formulas: some View {
        Section {
            ForEach($session.rows) { $row in
                let number = (session.rows.firstIndex { $0.id == row.id } ?? 0) + 1
                FormulaField(row: $row, number: number, typing: $typing) {
                    if session.rows.count > 1 {
                        Button("Remove Formula \(number)", systemImage: "minus.circle", role: .destructive) {
                            session.remove(row.id)
                        }
                        .buttonStyle(IconButtonStyle())
                    }
                }
            }
            if session.canAdd {
                Button("Add Formula", systemImage: "plus") { typing = session.add() }
                    .accessibilityIdentifier("addFormula")
            }
        } header: {
            Text("Formulas")
        } footer: {
            Text(
                "Try y = 2x + 1, y = sin(x)/x, y = |x| - 2 or x^2 + y^2 = 9. You can use sqrt, ln, log, exp, pi and e.")
        }
    }

    private func finish() {
        controller.answer(session.request, with: session.graph, of: session.formulas, in: model.visibleRect)
        model.revealSelection()
        dismiss()
    }
}

/// A formula, the color of its curve, and what is wrong with it.
private struct FormulaField<Accessory: View>: View {
    @Binding var row: GraphSession.Row
    let number: Int
    let typing: FocusState<UUID?>.Binding
    @ViewBuilder let accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                colorMenu
                TextField("Formula \(number)", text: $row.text, prompt: Text("y = sin(x)"))
                    .labelsHidden()
                    .autocorrectionDisabled()
                    #if os(iOS)
                        .textInputAutocapitalization(.never)
                    #endif
                    .focused(typing, equals: row.id)
                    .frame(minHeight: HitTarget.side)
                    .accessibilityHint(row.problem ?? "")
                    .accessibilityIdentifier("formula\(number)")
                accessory
            }
            if let problem = row.problem {
                Text(problem).font(.callout).foregroundStyle(.red).accessibilityIdentifier("formulaProblem\(number)")
            }
        }
    }

    private var colorMenu: some View {
        Menu {
            ForEach(Graph.palette, id: \.name) { name, color in
                Toggle(name, isOn: Binding(get: { row.color == color }, set: { _ in row.color = color }))
            }
        } label: {
            Circle().fill(row.color.color).frame(width: 20, height: 20).hitTarget()
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Color of Formula \(number)")
        .accessibilityValue(Graph.palette.first { $0.color == row.color }?.name ?? "Custom")
        .accessibilityIdentifier("formulaColor\(number)")
    }
}

/// What an axis shows: whatever fits, or from one number to another.
private struct AxisSection: View {
    let name: String
    @Binding var axis: GraphSession.Axis
    let shown: GraphSpan?

    var body: some View {
        Section {
            Toggle(
                "Automatic \(name) Range",
                isOn: Binding(get: { axis.isAutomatic }, set: { axis.setAutomatic($0, showing: shown) })
            )
            .accessibilityIdentifier("\(name)Automatic")
            if !axis.isAutomatic {
                HStack {
                    field("From", $axis.from)
                    Text("to").foregroundStyle(.secondary)
                    field("To", $axis.to)
                }
            }
        } footer: {
            if let problem = axis.problem {
                Text(problem).foregroundStyle(.red).accessibilityIdentifier("\(name)Problem")
            }
        }
    }

    private func field(_ title: String, _ text: Binding<String>) -> some View {
        TextField("\(title), \(name) Axis", text: text, prompt: Text(title))
            .labelsHidden()
            .autocorrectionDisabled()
            #if os(iOS)
                .keyboardType(.numbersAndPunctuation)
                .textInputAutocapitalization(.never)
            #endif
            .frame(minHeight: HitTarget.side)
            .accessibilityIdentifier("\(name)\(title)")
    }
}

/// The graph as it will be on the board.
private struct GraphPreview: View {
    let session: GraphSession
    let board: Board
    @Environment(\.colorScheme) private var scheme

    private static let height = 240.0

    var body: some View {
        let shape = session.preview
        let dark = board.isDark(inDarkMode: scheme == .dark)
        Canvas { context, size in
            let fit = min(size.width / shape.frame.width, size.height / shape.frame.height)
            guard fit.isFinite, fit > 0 else { return }
            context.translateBy(
                x: (size.width - shape.frame.width * fit) / 2, y: (size.height - shape.frame.height * fit) / 2)
            context.scaleBy(x: fit, y: fit)
            context.withCGContext { BoardRenderer(scale: fit, dark: dark).drawAlone(shape, in: $0) }
        }
        .frame(height: Self.height)
        .accessibilityElement()
        .accessibilityLabel("Preview")
        .accessibilityValue(session.summary)
    }
}

/// The selected graph in the inspector.
struct GraphSection: View {
    let controller: CanvasController
    let item: Item
    let shape: AnyColourCore.Shape

    var body: some View {
        Section("Graph") {
            let formulas = shape.formulas
            ForEach(formulas.indices, id: \.self) { i in
                Label {
                    Text(formulas[i])
                } icon: {
                    Image(systemName: "circle.fill").foregroundStyle((shape.graph ?? Graph()).color(of: i).color)
                }
            }
            if let scale = BoardRenderer.graphScale(of: shape) {
                Text("Shows \(scale.words).").foregroundStyle(.secondary)
            }
            Button("Edit Graph…") { controller.askForGraph(in: item.id) }
                .disabled(!controller.editor.board.isEditable(item))
                .accessibilityIdentifier("editGraph")
        }
    }
}
