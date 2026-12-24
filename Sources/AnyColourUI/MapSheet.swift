import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Makes a knowledge map from facts that somebody types, and shows it meanwhile.
struct MapSheet: View {
    let model: AppModel
    let controller: CanvasController
    @State private var session: MapSession
    @State private var selection: TextSelection?
    @FocusState private var isTyping: Bool
    @Environment(\.dismiss) private var dismiss

    /// Narrower than this the preview goes under the text.
    private static let twoColumns = 620.0
    private static let (textWidth, textHeight) = (320.0, 170.0)

    init(model: AppModel, controller: CanvasController, request: MapRequest) {
        (self.model, self.controller) = (model, controller)
        _session = State(initialValue: MapSession(request))
    }

    var body: some View {
        NavigationStack {
            GeometryReader { window in
                // Side by side where there is room, so that an iPad's keyboard covers neither.
                if window.size.width >= Self.twoColumns {
                    HStack(alignment: .top, spacing: 16) {
                        facts.frame(width: Self.textWidth)
                        picture
                    }
                } else {
                    VStack(spacing: 16) {
                        facts.frame(minHeight: Self.textHeight)
                        picture
                    }
                }
            }
            .padding()
            .navigationTitle("Knowledge Map")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(session.isNew ? "Add" : "Done") { finish() }
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(!session.isReady)
                        .accessibilityIdentifier("mapDone")
                }
            }
        }
        .sheetSize(width: 900, height: 600)
        #if os(iOS)
            .presentationSizing(.page)
        #endif
        .onAppear { isTyping = true }
    }

    // MARK: Text

    private var facts: some View {
        VStack(alignment: .leading, spacing: 8) {
            marks
            ForEach(session.problems, id: \.self) { problem in
                Text(problem).font(.callout).foregroundStyle(.red).accessibilityIdentifier("mapProblem")
            }
            TextEditor(text: $session.text, selection: $selection)
                .font(.body.monospaced())
                .autocorrectionDisabled()
                #if os(iOS)
                    // Also keeps two dashes from becoming one long one.
                    .keyboardType(.asciiCapable)
                #endif
                .focused($isTyping)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
                .overlay(alignment: .topLeading) { if session.text.isEmpty { example } }
                .accessibilityLabel("Facts")
                .accessibilityHint("One on each line, such as Garden, arrow, Tomatoes")
                .accessibilityIdentifier("mapText")
            help
        }
    }

    private var example: some View {
        Text(MapSession.example)
            .font(.body.monospaced())
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 11)
            .padding(.vertical, 14)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var marks: some View {
        HStack(spacing: HitTarget.spacing) {
            ForEach(MapSession.Mark.allCases) { mark in
                Button(mark.name, systemImage: mark.icon) { insert(mark) }
                    .help(mark.name)
                    .accessibilityIdentifier("mapMark-\(mark.name)")
            }
            Spacer(minLength: 0)
            if session.text.isEmpty {
                Button("Use Example") { session.text = MapSession.example }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("mapExample")
            }
        }
        .buttonStyle(IconButtonStyle())
        .font(.body)
    }

    private var help: some View {
        Text(
            """
            **Main:** or **Detail:** before names says what they are. \
            Write **Chunk#1** and **Chunk#2** for two that both say Chunk.
            """
        )
        .font(.footnote)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func insert(_ mark: MapSession.Mark) {
        var place: Range<String.Index>?
        if case .selection(let range) = selection?.indices, range.upperBound <= session.text.endIndex { place = range }
        selection = TextSelection(insertionPoint: session.insert(mark, at: place))
        isTyping = true
    }

    // MARK: Picture

    private var picture: some View {
        VStack(alignment: .leading, spacing: 8) {
            MapPreview(map: session.result, summary: session.summary, board: controller.editor.board)
            Text(session.summary).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("mapSummary")
            ScrollView(.horizontal) {
                MapThemePicker(chosen: session.theme) { session.theme = $0 }
            }
            .scrollIndicators(.hidden)
            if session.isNew {
                Toggle("Bigger Circles for Well-Connected Nodes", isOn: $session.biggerHubs)
                    .accessibilityIdentifier("biggerHubs")
            }
        }
    }

    private func finish() {
        controller.answer(
            session.request, with: session.read, theme: session.theme, biggerHubs: session.biggerHubs,
            in: model.visibleRect)
        model.showWholeSelection()
        dismiss()
    }
}

/// The map as it will be on the board, as large as fits.
private struct MapPreview: View {
    let map: KnowledgeMap
    let summary: String
    let board: Board
    @Environment(\.colorScheme) private var scheme

    private static let margin = 24.0

    var body: some View {
        let dark = board.isDark(inDarkMode: scheme == .dark)
        let ground = dark ? BoardRenderer.darkBackground : board.background
        Canvas { context, size in
            var shown = map.board
            (shown.background, shown.showsGrid) = (board.background, false)
            guard let area = shown.items.map(\.bounds).union?.insetBy(-Self.margin) else { return }
            let fit = min(size.width / area.width, size.height / area.height, 1)
            guard fit.isFinite, fit > 0 else { return }
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: fit, y: fit)
            context.translateBy(x: -area.midX, y: -area.midY)
            context.withCGContext { BoardRenderer(scale: fit, dark: dark).draw(shown, visible: area, in: $0) }
        }
        .background(ground.color)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.separator) }
        .accessibilityElement()
        .accessibilityLabel("Preview")
        .accessibilityValue(summary)
        .accessibilityIdentifier("mapPreview")
    }
}

private extension [Rect] {
    var union: Rect? { first.map { dropFirst().reduce($0) { $0.union($1) } } }
}

/// Themes as small pictures of themselves; one tap changes the whole map.
struct MapThemePicker: View {
    let chosen: MapTheme?
    let choose: (MapTheme) -> Void

    var body: some View {
        HStack(spacing: HitTarget.spacing) {
            ForEach(MapTheme.all) { theme in
                Button {
                    choose(theme)
                } label: {
                    swatch(theme)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen == theme ? .isSelected : [])
                .accessibilityIdentifier("mapTheme-\(theme.name)")
            }
        }
    }

    private func swatch(_ theme: MapTheme) -> some View {
        let edge = RoundedRectangle(cornerRadius: 10)
        return VStack(spacing: 4) {
            HStack(spacing: -4) {
                circle(theme.node(.main), 22)
                circle(theme.node(.item), 18)
                circle(theme.node(.detail), 18)
            }
            Text(theme.name).font(.caption)
        }
        .padding(8)
        .frame(minWidth: 72, minHeight: HitTarget.side)
        .contentShape(.rect)
        // The outline says "selected" without relying on color.
        .background { if chosen == theme { edge.fill(.tint.opacity(0.15)).strokeBorder(.tint, lineWidth: 2) } }
    }

    private func circle(_ look: MapTheme.Node, _ size: Double) -> some View {
        Circle().fill(look.fill.color)
            .overlay { Circle().strokeBorder((look.edge ?? look.fill).color, lineWidth: 1.5) }
            .frame(width: size, height: size)
    }
}
