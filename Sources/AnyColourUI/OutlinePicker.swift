import AnyColourCore
import SwiftUI

/// Chooses what a line leads to, or the frame something goes to, by name. Type, and press Return for the first.
struct OutlinePicker: View {
    let board: BoardContext
    let choice: OutlineChoice
    @State private var query = ""
    @State private var chosen = 0
    @FocusState private var isTyping: Bool
    @Environment(\.dismiss) private var dismiss

    private struct Option: Identifiable {
        /// `nil` is outside every frame.
        let id: UUID?
        let name: String
        let detail: String
    }

    var body: some View {
        let found = options
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Search", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($isTyping)
                    // What was found by now: the last letters may have come after the list was drawn.
                    .onSubmit { if options.indices.contains(chosen) { pick(options[chosen]) } }
                    .onChange(of: query) { chosen = 0 }
                    .onKeyPress(.downArrow) { move(to: chosen + 1) }
                    .onKeyPress(.upArrow) { move(to: chosen - 1) }
                    .accessibilityIdentifier("pickerSearch")
                    .padding()
                list(found)
            }
            .navigationTitle(title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .sheetSize(width: 380, height: 420)
        .onAppear { isTyping = true }
    }

    private func list(_ found: [Option]) -> some View {
        ScrollViewReader { scroll in
            List {
                ForEach(Array(found.enumerated()), id: \.element.id) { index, option in
                    row(option, isChosen: index == chosen)
                }
            }
            .listStyle(.plain)
            .overlay { if found.isEmpty { ContentUnavailableView.search(text: query) } }
            .onChange(of: chosen) { if found.indices.contains(chosen) { scroll.scrollTo(found[chosen].id) } }
        }
    }

    private func row(_ option: Option, isChosen: Bool) -> some View {
        Button {
            pick(option)
        } label: {
            VStack(alignment: .leading) {
                Text(option.name)
                if !option.detail.isEmpty { Text(option.detail).font(.caption).foregroundStyle(Color.secondary) }
            }
            .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(Rectangle().fill(.tint.opacity(isChosen ? 0.2 : 0)))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("pickerRow")
    }

    private func move(to index: Int) -> KeyPress.Result {
        guard options.indices.contains(index) else { return .ignored }
        chosen = index
        return .handled
    }

    private func pick(_ option: Option) {
        dismiss()
        OutlineActions(board: board).choose(option.id, for: choice)
    }

    // MARK: What there is to choose from

    private var outline: BoardOutline {
        var list = board.controller.outline
        list.words = board.model.inkText.drawings
        return list
    }

    private var title: String {
        switch choice {
        case .connecting(let id): "Connect “\(outline.name(of: id))” to"
        case .moving(let id): "Move “\(outline.name(of: id))” to"
        }
    }

    private var options: [Option] {
        let list = outline
        let all: [Option]
        switch choice {
        case .connecting(let id):
            all = board.controller.targets(for: id).map { option($0.id, in: list) }
        case .moving(let id):
            let outside = Option(id: nil, name: OutlineChoice.outside, detail: "")
            all =
                board.editor.frames(for: id).map { option($0, in: list) }
                + (board.editor.canTakeOut(id) ? [outside] : [])
        }
        return query.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    /// Two things may say the same, so each says what it is and the frame it is in.
    private func option(_ id: UUID, in outline: BoardOutline) -> Option {
        let (name, kind) = (outline.name(of: id), outline.kindName(of: id))
        let place = outline.frame(around: id).map { "in \(outline.name(of: $0))" }
        return Option(
            id: id, name: name, detail: [name == kind ? nil : kind, place].compactMap(\.self).joined(separator: ", "))
    }
}
