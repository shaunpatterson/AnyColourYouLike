import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Builds a sequence diagram: who takes part, and what happens between them, one step after the other. Beside it is
/// what that looks like, and the same as text for whoever would rather type.
struct SequenceSheet: View {
    enum Side: String, CaseIterable { case steps = "Steps", text = "Text" }

    let model: AppModel
    let controller: CanvasController
    @State private var session: SequenceSession
    @State private var side = Side.steps
    @State private var isLeaving = false
    @Environment(\.dismiss) private var dismiss

    /// With less room than this, steps and text take turns.
    private static let wide = 780.0
    /// An arrow with its words beside it needs this much, and a handle to drag it by.
    private static let roomy = HitTarget.side > 28 ? 520.0 : 440.0

    init(model: AppModel, controller: CanvasController, request: SequenceRequest) {
        (self.model, self.controller) = (model, controller)
        _session = State(initialValue: SequenceSession(request))
    }

    var body: some View {
        NavigationStack {
            GeometryReader { space in
                if space.size.width >= Self.wide {
                    let width = space.size.width * 0.48
                    HStack(spacing: 0) {
                        SequenceStepsPane(session: session).frame(width: width)
                            .environment(\.isTight, width < Self.roomy)
                        Divider()
                        VStack(spacing: 0) {
                            SequencePreview(session: session, board: controller.editor.board)
                            Divider()
                            SequenceTextPane(session: session).frame(height: space.size.height * 0.36)
                        }
                    }
                } else {
                    narrow(space.size.height).environment(\.isTight, space.size.width < Self.roomy)
                }
            }
            .navigationTitle(session.isNew ? "Sequence Diagram" : "Edit Sequence Diagram")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { buttons }
        }
        .sheetSize(width: 980, height: 680)
        .presentationSizing(.page)
        .interactiveDismissDisabled(session.hasChanges)
    }

    private func narrow(_ height: Double) -> some View {
        VStack(spacing: 0) {
            // The keyboard leaves little, which is needed for what is typed.
            if height > 420 {
                SequencePreview(session: session, board: controller.editor.board).frame(height: height * 0.36)
                Divider()
            }
            Picker("Show", selection: $side) {
                ForEach(Side.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(8)
            .accessibilityIdentifier("sequenceSide")
            switch side {
            case .steps: SequenceStepsPane(session: session)
            case .text: SequenceTextPane(session: session)
            }
        }
    }

    @ToolbarContentBuilder private var buttons: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { if session.hasChanges { isLeaving = true } else { dismiss() } }
                .accessibilityIdentifier("sequenceCancel")
                .confirmationDialog("Discard what you have changed?", isPresented: $isLeaving) {
                    Button("Discard Changes", role: .destructive) { dismiss() }
                    Button("Keep Editing", role: .cancel) {}
                }
        }
        ToolbarItem {
            Button("Undo", systemImage: "arrow.uturn.backward") { session.undo() }
                .disabled(!session.canUndo)
                .accessibilityIdentifier("sequenceUndo")
        }
        ToolbarItem(placement: .confirmationAction) {
            Button(session.isNew ? "Add" : "Done") { finish() }
                .disabled(!session.isReady)
                .accessibilityIdentifier("sequenceDone")
        }
    }

    private func finish() {
        controller.answer(
            session.request, with: session.diagram, session.theme, tidied: session.isTidied, in: model.visibleRect)
        model.revealSelection()
        dismiss()
    }
}

/// The diagram as it will be on the board, as large as there is room for.
private struct SequencePreview: View {
    let session: SequenceSession
    let board: Board
    @Environment(\.colorScheme) private var scheme

    /// Any smaller, and the words cannot be read: then it scrolls.
    private static let scales = 0.6...1.0
    private static let margin = 12.0

    var body: some View {
        VStack(spacing: 0) {
            SequenceLook(session: session)
            if session.diagram.isEmpty { invitation } else { picture }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var invitation: some View {
        ContentUnavailableView {
            Label("Who Takes Part?", systemImage: "person.2")
        } description: {
            Text("Name two or more people or things, such as Browser and Server. Then add what happens between them.")
        } actions: {
            Button("Start from an Example") { session.useExample() }.accessibilityIdentifier("sequenceExample")
        }
    }

    private var picture: some View {
        let items = session.preview
        let dark = board.isDark(inDarkMode: scheme == .dark)
        let canvas = dark ? BoardRenderer.darkBackground : board.background
        let frame = items.first?.frame ?? Rect(x: 0, y: 0, width: 1, height: 1)
        return GeometryReader { space in
            let fit = (space.size.width - 2 * Self.margin) / frame.width
            let scale = min(max(fit, Self.scales.lowerBound), Self.scales.upperBound)
            // The title is above the frame.
            let top = 24 * scale + Self.margin
            ScrollView([.horizontal, .vertical]) {
                Canvas { context, _ in
                    context.translateBy(x: Self.margin, y: top)
                    context.scaleBy(x: scale, y: scale)
                    context.withCGContext {
                        BoardRenderer(scale: scale, dark: dark).drawAlone(items, on: board.background, in: $0)
                    }
                }
                .frame(
                    width: max(space.size.width, frame.width * scale + 2 * Self.margin),
                    height: frame.height * scale + top + Self.margin)
            }
        }
        .background(canvas.color)
        .accessibilityElement()
        .accessibilityLabel("Preview")
        .accessibilityValue(session.summary)
        .accessibilityIdentifier("sequencePreview")
    }
}

/// The colors of the diagram, and whether its messages are numbered.
private struct SequenceLook: View {
    @Bindable var session: SequenceSession

    var body: some View {
        HStack {
            Picker("Colors", selection: $session.theme) {
                ForEach(SequenceTheme.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .fixedSize()
            .accessibilityIdentifier("sequenceColors")
            Spacer()
            Toggle(
                "Number Messages",
                isOn: Binding(
                    get: { session.diagram.numbering != nil },
                    set: { on in session.change { $0.numbering = on ? .init() : nil } })
            )
            .fixedSize()
            .disabled(!session.canBuild)
            .accessibilityIdentifier("sequenceNumbers")
        }
        .frame(minHeight: HitTarget.side)
        .padding(.horizontal)
        .padding(.vertical, 4)
    }
}

/// The diagram as Mermaid writes it, and what is odd about it.
private struct SequenceTextPane: View {
    let session: SequenceSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("The same as text, in Mermaid").font(.caption).foregroundStyle(.secondary)
            // First, so that it is in sight above the keyboard.
            if !session.problems.isEmpty { problems }
            TextEditor(text: Binding(get: { session.text }, set: { session.type($0) }))
                .font(.system(.body, design: .monospaced))
                .autocorrectionDisabled()
                #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.asciiCapable)
                #endif
                .accessibilityLabel("Diagram as Text")
                .accessibilityIdentifier("sequenceText")
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var problems: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(session.problems.enumerated()), id: \.offset) { i, problem in
                    Label(problem.text, systemImage: problem.isError ? "exclamationmark.triangle.fill" : "info.circle")
                        .font(.callout)
                        .foregroundStyle(problem.isError ? Color.red : .secondary)
                        .accessibilityIdentifier("sequenceProblem\(i + 1)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 84)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The selected diagram in the inspector.
struct SequenceSection: View {
    let controller: CanvasController
    let frame: Item

    var body: some View {
        Section("Sequence Diagram") {
            Button("Edit Sequence Diagram…") {
                controller.askForSequence(in: controller.editor.selectedItems.first?.id ?? frame.id)
            }
            .disabled(!controller.editor.board.isEditable(frame))
            .accessibilityIdentifier("editSequence")
        }
    }
}
