import AnyColourCore
import SwiftUI

/// The strip of drawing and inserting tools above the canvas. The widest layout that fits is used.
struct ToolStrip: View {
    let board: BoardContext

    @AppStorage(ToolSettings.showsAllKey) private var showsAll = true

    private static let padding = 6.0
    private static let dividerHeight = 20.0

    private var current: Tool { board.controller.tool }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if showsAll {
                strip(.full)
                strip(.regular)
                strip(.narrow)
            } else {
                strip(.simple)
            }
            strip(.tight)
        }
        .frame(maxWidth: .infinity)
        // Beyond this the icons would crowd each other out; holding one shows it large instead.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func strip(_ layout: ToolStripLayout) -> some View {
        HStack(spacing: HitTarget.spacing) {
            ForEach(Array(layout.entries.enumerated()), id: \.offset) { _, entry in view(entry, in: layout) }
        }
        .padding(Self.padding)
    }

    @ViewBuilder private func view(_ entry: ToolStripLayout.Entry, in layout: ToolStripLayout) -> some View {
        switch entry {
        case .tool(let choice) where choice.tool == .eraser && current == .eraser:
            // Its settings are where the finger already is.
            menu(choice.title, choice.icon, id: "tool-\(choice.title)", active: true) { EraserItems(board: board) }
        case .tool(let choice): toolButton(choice)
        case .divider: Divider().frame(height: Self.dividerHeight)
        case .shapes:
            menu("Shapes", "square.on.circle", id: "tool-shapes", active: isShape) { ShapeItems(board: board) }
        case .lines:
            let line = [ToolChoice.line, .arrow].first { $0.tool == current }
            menu("Lines", line?.icon ?? "line.diagonal", id: "tool-lines", active: line != nil) {
                ToolItems(board: board, choices: [.line, .arrow])
            }
        case .insert: menu("Insert", "plus", id: "insert") { InsertItems(board: board) }
        case .stickers: menu("Stickers", "face.smiling", id: "stickers") { StickerItems(model: board.model) }
        case .more: moreMenu(layout)
        }
    }

    private var isShape: Bool { if case .shape = current { true } else { false } }

    /// Whatever this layout has no room for, showing the tool chosen from it.
    private func moreMenu(_ layout: ToolStripLayout) -> some View {
        let hasShapes = layout.entries.contains(.shapes)
        let chosen = layout.folded.first { $0.tool == current }
        let icon = chosen?.icon ?? (isShape && !hasShapes ? "square.on.circle" : "ellipsis")
        return menu("More Tools", icon, id: "tool-more", active: chosen != nil || isShape && !hasShapes) {
            ToolItems(board: board, choices: layout.folded)
            Divider()
            if !hasShapes { Menu("Shapes", systemImage: "square.on.circle") { ShapeItems(board: board) } }
            Menu("Stickers", systemImage: "face.smiling") { StickerItems(model: board.model) }
            Divider()
            AllToolsItem()
        }
    }

    private func menu(
        _ title: String, _ icon: String, id: String, active: Bool = false, @ViewBuilder items: () -> some View
    ) -> some View {
        Menu(content: items) {
            Label {
                Text(title)
            } icon: {
                HStack(spacing: 2) {
                    Image(systemName: icon)
                    Image(systemName: "chevron.down").imageScale(.small).font(.caption2)
                }
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(IconButtonStyle(selected: active))
        .fixedSize()
        .help(title)
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func toolButton(_ choice: ToolChoice) -> some View {
        let selected = current == choice.tool
        return Button(choice.title, systemImage: choice.icon) { board.choose(choice.tool) }
            .buttonStyle(IconButtonStyle(selected: selected))
            .help("\(choice.title) (\(String(choice.key.character).uppercased()))")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("tool-\(choice.title)")
    }
}

/// Tools as menu items, the current one ticked.
struct ToolItems: MenuContent {
    let board: BoardContext
    let choices: [ToolChoice]
    /// Bare letters. They are for the menu bar, where they work however the strip is folded.
    var hasShortcuts = false

    /// A letter typed into a field is text first.
    private var listening: Bool { hasShortcuts && board.controller.editingItem == nil && !board.panels.isTyping }

    var entries: [MenuEntry] {
        for choice in choices {
            MenuCommand(choice.title, systemImage: choice.icon) { board.choose(choice.tool) }
                .ticked(board.controller.tool == choice.tool)
                .keyboardShortcut(listening ? KeyboardShortcut(choice.key, modifiers: []) : nil)
                .accessibilityIdentifier("tool-\(choice.title)")
        }
    }
}
