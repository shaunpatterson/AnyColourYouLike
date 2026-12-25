import AnyColourCore
import SwiftUI

extension NodeKind {
    var name: String {
        switch self {
        case .main: "Main"
        case .item: "Item"
        case .detail: "Detail"
        case .faded: "Faded"
        }
    }
}

extension LineKind {
    var name: String {
        switch self {
        case .solid: "Solid Line"
        case .dashed: "Dashed Line"
        case .strong: "Thick Line"
        case .accent: "Thick Line, Second Color"
        }
    }
}

/// Everything about knowledge maps, in the Arrange menu and beside the selection.
struct MapItems: MenuContent {
    let controller: CanvasController

    private var editor: Editor { controller.editor }

    var entries: [MenuEntry] {
        let items = editor.selectedItems
        let nodes = items.filter(\.canBeNode)
        let lines = items.filter(\.canBeMapLine)
        MenuSection {
            MenuCommand("Add Connected Node") { if let id = nodes.first?.id { controller.addConnectedNode(to: id) } }
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
                .accessibilityIdentifier("addConnectedNode")
                .disabled(items.count != 1 || nodes.isEmpty)
            MenuCommand("Edit as Text…") { controller.askForMapText() }.accessibilityIdentifier("editMapText")
            MenuCommand("Arrange Nodes") { editor.arrangeMap() }.accessibilityIdentifier("arrangeMap")
            MenuCommand("Arrange with Bigger Hubs") { editor.arrangeMap(biggerHubs: true) }
        }
        .disabled(nodes.isEmpty && lines.isEmpty && !hasMap)
        MenuSection("Theme") {
            for theme in MapTheme.all {
                MenuCommand(theme.name) { editor.setMapTheme(theme) }.accessibilityIdentifier("theme-\(theme.name)")
            }
        }
        .disabled(nodes.isEmpty && lines.isEmpty && !hasMap)
        MenuSection("Kind") {
            for kind in NodeKind.allCases {
                MenuCommand(kind.name) { editor.setNodeKind(kind) }
                    .ticked(state(nodes, kind) { $0.node })
                    .accessibilityIdentifier("kind-\(kind.name)")
            }
        }
        .disabled(nodes.isEmpty)
        MenuSection("Line") {
            for kind in LineKind.allCases {
                MenuCommand(kind.name) { editor.setLineKind(kind) }.ticked(state(lines, kind) { $0.line })
            }
        }
        .disabled(lines.isEmpty)
    }

    private var hasMap: Bool { editor.board.items.contains { $0.meta.mapPart != nil } }

    private func state<Kind: Equatable>(_ items: [Item], _ kind: Kind, _ read: (MapPart) -> Kind) -> Shared<Bool> {
        Shared(items.map { $0.meta.mapPart.map(read) == kind })
    }
}

/// The knowledge map that is selected, in the inspector.
struct MapSection: View {
    let controller: CanvasController

    private var editor: Editor { controller.editor }

    var body: some View {
        Section("Knowledge Map") {
            ScrollView(.horizontal) {
                MapThemePicker(chosen: editor.selectedItems.first { $0.meta.mapPart != nil }?.meta.mapPart?.look) {
                    editor.setMapTheme($0)
                }
            }
            .scrollIndicators(.hidden)
            Menu("Knowledge Map Commands") { MapItems(controller: controller) }
                .accessibilityIdentifier("mapCommands")
        }
    }
}
