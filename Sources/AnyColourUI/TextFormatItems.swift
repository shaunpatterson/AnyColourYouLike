import AnyColourCore
import SwiftUI

/// The looks on offer for text, and their names.
enum TextChoices {
    static let sizes = 9.0...96.0
    static let sizeStep = 2.0
    static let commonSizes = [12.0, 14, 17, 20, 24, 34, 48, 64]
    static let fonts = ["Helvetica Neue", "Avenir Next", "Georgia", "Times New Roman", "Menlo", "Noteworthy"]
    /// Light enough for black text to be read on them.
    static let highlights: [(name: String, color: RGBA)] = [
        ("Yellow", RGBA(r: 1, g: 0.92, b: 0.4)), ("Green", RGBA(r: 0.72, g: 0.93, b: 0.68)),
        ("Blue", RGBA(r: 0.7, g: 0.86, b: 1)), ("Pink", RGBA(r: 1, g: 0.77, b: 0.86)),
        ("Orange", RGBA(r: 1, g: 0.83, b: 0.58)),
    ]

    static func name(of list: TextLine.List) -> String {
        switch list {
        case .plain: "None"
        case .bullet: "Bullets"
        case .numbered: "Numbers"
        case .checklist: "Checklist"
        }
    }

    static func name(ofHighlight state: Shared<RGBA?>) -> String {
        guard let value = state.value else { return "Mixed" }
        guard let color = value else { return "None" }
        return highlights.first { $0.color == color }?.name ?? "Custom"
    }
}

@MainActor
extension CanvasController {
    func resizeText(by direction: Double) {
        let sizes = TextChoices.sizes
        setTextStyle {
            $0.size = min(sizes.upperBound, max(sizes.lowerBound, $0.size + direction * TextChoices.sizeStep))
        }
    }
}

/// Bold, italic, underline and strikethrough, in the inspector and in the Format menu.
struct TextStyleToggles: MenuContent {
    let controller: CanvasController
    let values: SelectionValues

    var entries: [MenuEntry] {
        toggle("Bold", values.text(\.bold)) { $0.bold = $1 }
            .keyboardShortcut("b")
        toggle("Italic", values.text(\.italic)) { $0.italic = $1 }
            .keyboardShortcut("i")
        toggle("Underline", values.text { $0.underline == true }) { $0.underline = $1 ? true : nil }
            .keyboardShortcut("u")
        toggle("Strikethrough", values.text { $0.strikethrough == true }) { $0.strikethrough = $1 ? true : nil }
            .keyboardShortcut("x", modifiers: [.command, .shift])
    }

    private func toggle(
        _ title: String, _ state: Shared<Bool>, set: @escaping (inout TextStyle, Bool) -> Void
    ) -> MenuCommand {
        MenuCommand(title) { controller.setTextStyle { set(&$0, state.value != true) } }.ticked(state)
    }
}

struct FontItems: MenuContent {
    let controller: CanvasController
    let values: SelectionValues

    var entries: [MenuEntry] {
        for font in [nil] + TextChoices.fonts {
            MenuCommand(font ?? "System") {
                controller.setTextStyle { $0.font = font }
            }
            .ticked(values.text(\.font) == .one(font))
        }
    }
}

struct SizeItems: MenuContent {
    let controller: CanvasController
    let values: SelectionValues
    /// Only the menu bar listens for keys, so that nothing happens twice.
    var hasShortcuts = false

    private func shortcut(_ key: KeyEquivalent) -> KeyboardShortcut? {
        hasShortcuts ? KeyboardShortcut(key, modifiers: [.command, .shift]) : nil
    }

    var entries: [MenuEntry] {
        MenuCommand("Bigger") { controller.resizeText(by: 1) }.keyboardShortcut(shortcut("."))
        MenuCommand("Smaller") { controller.resizeText(by: -1) }.keyboardShortcut(shortcut(","))
        for size in TextChoices.commonSizes {
            MenuCommand("\(Int(size)) pt") {
                controller.setTextStyle { $0.size = size }
            }
            .ticked(values.text(\.size) == .one(size))
        }
    }
}

struct TextColorItems: MenuContent {
    let controller: CanvasController
    let values: SelectionValues

    var entries: [MenuEntry] {
        for (name, color) in ColorSwatches.palette {
            MenuCommand(name) {
                controller.setTextStyle { $0.color = color }
            }
            .ticked(values.text(\.color) == .one(color))
        }
    }
}

struct HighlightItems: MenuContent {
    let controller: CanvasController
    let values: SelectionValues

    var entries: [MenuEntry] {
        MenuCommand("None") {
            controller.setTextStyle { $0.highlight = nil }
        }
        .ticked(values.text(\.highlight) == .one(nil))
        for (name, color) in TextChoices.highlights {
            MenuCommand(name) {
                controller.setTextStyle { $0.highlight = color }
            }
            .ticked(values.text(\.highlight) == .one(color))
        }
    }
}

struct ListItems: MenuContent {
    let controller: CanvasController
    let values: SelectionValues
    var hasShortcuts = false

    var entries: [MenuEntry] {
        for list in TextLine.List.allCases {
            MenuCommand(TextChoices.name(of: list)) {
                controller.setList(list)
            }
            .ticked(values.lists == .one(list))
            .keyboardShortcut(
                hasShortcuts && list == .checklist ? KeyboardShortcut("l", modifiers: [.command, .shift]) : nil)
        }
        MenuCommand("Increase Indent") { controller.indentText(by: 1) }
        MenuCommand("Decrease Indent") { controller.indentText(by: -1) }
        DueItems(controller: controller, boxes: controller.boxesInHand)
    }
}

/// Opens the addresses the selected text links to, which are named so that nobody is taken somewhere unexpected.
struct TextLinkItems: MenuContent {
    let links: [URL]

    /// Links come from board files too: only web addresses are offered.
    @MainActor
    static func links(_ controller: CanvasController) -> [URL] {
        var seen: Set<URL> = []
        return controller.textLinks.compactMap(WebAddress.url).filter { seen.insert($0).inserted }
    }

    var entries: [MenuEntry] {
        for url in links {
            MenuCommand("Open \(url.host() ?? url.absoluteString)") { WebAddress.open(url) }.keyRule(.never)
        }
    }
}

/// Links in the text of the selected item, beside the other quick actions.
struct TextLinkMenu: View {
    let controller: CanvasController

    var body: some View {
        let links = TextLinkItems.links(controller)
        if !links.isEmpty {
            Menu {
                TextLinkItems(links: links)
            } label: {
                Label("Open Link in Text", systemImage: "safari")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(IconButtonStyle())
            .fixedSize()
            .accessibilityIdentifier("quickLinks")
        }
    }
}

/// The Format menu.
struct TextFormatItems: MenuContent {
    let board: BoardContext

    private var controller: CanvasController { board.controller }

    var entries: [MenuEntry] {
        let values = SelectionValues(controller)
        MenuSection { TextStyleToggles(controller: controller, values: values) }
            .disabled(values.textStyles.isEmpty)
        MenuSection {
            SubMenu("Text Style") {
                TextStyleItems(model: board.model) { style in controller.setTextStyle { $0 = style } }
            }
            SubMenu("Font") { FontItems(controller: controller, values: values) }
            SubMenu("Size") { SizeItems(controller: controller, values: values, hasShortcuts: true) }
            SubMenu("Text Color") { TextColorItems(controller: controller, values: values) }
            SubMenu("Highlight") { HighlightItems(controller: controller, values: values) }
            SubMenu("List") { ListItems(controller: controller, values: values, hasShortcuts: true) }
        }
        .disabled(values.textStyles.isEmpty)
        // The same keys find a tool when no words are chosen.
        let canLink = controller.typing?.canLink == true
        MenuCommand("Add Link…") { board.panels.linkingText = true }
            .keyboardShortcut("k")
            .givesWay(!canLink)
            .disabled(!canLink)
        let links = TextLinkItems.links(controller)
        SubMenu("Open Link") { TextLinkItems(links: links) }.disabled(links.isEmpty)
    }
}

extension WebAddress {
    /// Opens a page in the browser.
    @MainActor
    static func open(_ url: URL) {
        #if canImport(UIKit)
            UIApplication.shared.open(url)
        #else
            NSWorkspace.shared.open(url)
        #endif
    }
}
