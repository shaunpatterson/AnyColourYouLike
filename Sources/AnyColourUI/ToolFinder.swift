import AnyColourCore
import SwiftUI

/// A command as Find a Tool lists it.
@MainActor
struct FoundCommand: Identifiable {
    /// With the menu it is in when its own name says too little: "Align: Left".
    let title: String
    let place: CommandPlace
    let command: MenuCommand
    let key: CommandKey

    nonisolated let id: String

    /// Every command of every menu, in the order of the menus.
    static func all(_ board: BoardContext) -> [Self] {
        CommandPlace.allCases.flatMap { place in
            list(place.entries(board), in: place, under: "", isEnabled: true)
        }
    }

    private static func list(
        _ entries: [MenuEntry], in place: CommandPlace, under menu: String, isEnabled: Bool
    ) -> [Self] {
        entries.flatMap { entry -> [Self] in
            switch entry {
            case .command(let one):
                let name = menu.isEmpty ? one.title : "\(menu): \(one.title)"
                return [
                    Self(
                        title: name, place: place, command: one.disabled(!isEnabled), key: one.key(in: menu),
                        id: "\(place) \(name) \(one.identifier)")
                ]
            case .menu(let inner):
                return list(inner.entries(), in: place, under: inner.title, isEnabled: isEnabled && inner.isEnabled)
            case .section(let section):
                return list(section.entries, in: place, under: menu, isEnabled: isEnabled && section.isEnabled)
            case .note: return []
            }
        }
    }

    var searchEntry: CommandSearch.Entry {
        CommandSearch.Entry(title: title, words: EverydayWords.words(for: title), place: place.title)
    }

    /// The commands that answer to `query`, best first. What cannot be done now comes after what can.
    static func matching(_ query: String, on board: BoardContext) -> [Self] {
        let commands = all(board)
        let matches = CommandSearch.matches(query, in: commands.map(\.searchEntry)).map { commands[$0] }
        return matches.filter(\.command.isEnabled) + matches.filter { !$0.command.isEnabled }
    }
}

/// Type what you want to do, and do it. Also says where the command lives, for next time.
struct ToolFinder: View {
    let board: BoardContext
    @State private var query: String
    @State private var chosen = 0
    @FocusState private var focused: Bool

    private static let shown = 7
    private static let width = 420.0
    private static let corner = 16.0

    init(board: BoardContext, query: String) {
        self.board = board
        _query = State(initialValue: query)
    }

    var body: some View {
        let found = Array(FoundCommand.matching(query, on: board).prefix(Self.shown))
        VStack(spacing: 0) {
            field(found)
            if !query.isEmpty {
                Divider()
                if found.isEmpty {
                    Text("Nothing found. Try another word.")
                        .foregroundStyle(.secondary)
                        .padding()
                        .accessibilityIdentifier("noToolFound")
                }
                ForEach(Array(found.enumerated()), id: \.element.id) { index, command in
                    row(command, isChosen: index == chosen)
                }
            }
        }
        .frame(maxWidth: Self.width)
        .background(.regularMaterial)
        .clipShape(.rect(cornerRadius: Self.corner))
        .shadow(radius: 8, y: 2)
        .padding(8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Find a Tool")
        .accessibilityAddTraits(.isModal)
        .onAppear {
            focused = true
            board.model.lookAtClipboard(GeneralPasteboard())
        }
    }

    private func field(_ found: [FoundCommand]) -> some View {
        HStack {
            // The field says the same.
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Try “photo”, “print” or “line up”", text: $query)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .focused($focused)
                .onSubmit { if found.indices.contains(chosen) { run(found[chosen]) } }
                .onChange(of: query) { chosen = 0 }
                .onKeyPress(.downArrow) { choose(chosen + 1, of: found) }
                .onKeyPress(.upArrow) { choose(chosen - 1, of: found) }
                .accessibilityIdentifier("toolField")
            Button("Close", systemImage: "xmark") { board.panels.findingTool = false }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(IconButtonStyle())
        }
        .padding(.leading, 12)
        .padding(4)
    }

    private func choose(_ index: Int, of found: [FoundCommand]) -> KeyPress.Result {
        guard found.indices.contains(index) else { return .ignored }
        chosen = index
        return .handled
    }

    private func row(_ found: FoundCommand, isChosen: Bool) -> some View {
        Button {
            run(found)
        } label: {
            HStack {
                if let icon = found.command.icon { Image(systemName: icon).frame(width: 24).accessibilityHidden(true) }
                VStack(alignment: .leading) {
                    Text(found.title)
                    Text(found.command.isEnabled ? found.place.title : "\(found.place.title). Not available now")
                        .font(.caption)
                        // Not the style of the same name, which is a paler tint of the button and hard to read.
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: HitTarget.side)
            .contentShape(.rect)
            .background { if isChosen { Rectangle().fill(.tint.opacity(0.2)) } }
        }
        .buttonStyle(.plain)
        .disabled(!found.command.isEnabled)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("foundTool")
    }

    private func run(_ found: FoundCommand) {
        guard found.command.isEnabled else { return }
        // First, because the command may open something in its place.
        board.panels.findingTool = false
        found.command.run()
    }
}

/// Opens Find a Tool from a menu.
struct ToolFinderItem: MenuContent {
    let panels: BoardPanels?
    /// Whether words are chosen that the same keys would make a link of.
    let isLinking: Bool

    var entries: [MenuEntry] {
        MenuCommand("Find a Tool…", systemImage: "questionmark.circle") { panels?.findingTool.toggle() }
            .keyboardShortcut("k")
            .givesWay(isLinking)
            .disabled(panels == nil)
            .accessibilityIdentifier("findTool")
    }
}
