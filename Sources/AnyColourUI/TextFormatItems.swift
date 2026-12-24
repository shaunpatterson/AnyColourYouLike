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
struct TextStyleToggles: View {
    let controller: CanvasController
    let values: SelectionValues

    var body: some View {
        SharedToggle("Bold", values.text(\.bold)) { on in controller.setTextStyle { $0.bold = on } }
            .keyboardShortcut("b")
        SharedToggle("Italic", values.text(\.italic)) { on in controller.setTextStyle { $0.italic = on } }
            .keyboardShortcut("i")
        SharedToggle("Underline", values.text { $0.underline == true }) { on in
            controller.setTextStyle { $0.underline = on ? true : nil }
        }
        .keyboardShortcut("u")
        SharedToggle("Strikethrough", values.text { $0.strikethrough == true }) { on in
            controller.setTextStyle { $0.strikethrough = on ? true : nil }
        }
        .keyboardShortcut("x", modifiers: [.command, .shift])
    }
}

/// One of several choices in a menu, ticked when it is the one in use.
private struct ChoiceItem: View {
    let title: String
    let chosen: Bool
    let choose: () -> Void

    var body: some View { Toggle(title, isOn: Binding(get: { chosen }, set: { _ in choose() })) }
}

struct FontItems: View {
    let controller: CanvasController
    let values: SelectionValues

    var body: some View {
        ForEach([nil] + TextChoices.fonts, id: \.self) { font in
            ChoiceItem(title: font ?? "System", chosen: values.text(\.font) == .one(font)) {
                controller.setTextStyle { $0.font = font }
            }
        }
    }
}

struct SizeItems: View {
    let controller: CanvasController
    let values: SelectionValues
    /// Only the menu bar listens for keys, so that nothing happens twice.
    var hasShortcuts = false

    private func shortcut(_ key: KeyEquivalent) -> KeyboardShortcut? {
        hasShortcuts ? KeyboardShortcut(key, modifiers: [.command, .shift]) : nil
    }

    var body: some View {
        Button("Bigger") { controller.resizeText(by: 1) }.keyboardShortcut(shortcut("."))
        Button("Smaller") { controller.resizeText(by: -1) }.keyboardShortcut(shortcut(","))
        Divider()
        ForEach(TextChoices.commonSizes, id: \.self) { size in
            ChoiceItem(title: "\(Int(size)) pt", chosen: values.text(\.size) == .one(size)) {
                controller.setTextStyle { $0.size = size }
            }
        }
    }
}

struct TextColorItems: View {
    let controller: CanvasController
    let values: SelectionValues

    var body: some View {
        ForEach(ColorSwatches.palette, id: \.name) { name, color in
            ChoiceItem(title: name, chosen: values.text(\.color) == .one(color)) {
                controller.setTextStyle { $0.color = color }
            }
        }
    }
}

struct HighlightItems: View {
    let controller: CanvasController
    let values: SelectionValues

    var body: some View {
        ChoiceItem(title: "None", chosen: values.text(\.highlight) == .one(nil)) {
            controller.setTextStyle { $0.highlight = nil }
        }
        ForEach(TextChoices.highlights, id: \.name) { name, color in
            ChoiceItem(title: name, chosen: values.text(\.highlight) == .one(color)) {
                controller.setTextStyle { $0.highlight = color }
            }
        }
    }
}

struct ListItems: View {
    let controller: CanvasController
    let values: SelectionValues
    var hasShortcuts = false

    var body: some View {
        ForEach(TextLine.List.allCases, id: \.self) { list in
            ChoiceItem(title: TextChoices.name(of: list), chosen: values.lists == .one(list)) {
                controller.setList(list)
            }
            .keyboardShortcut(
                hasShortcuts && list == .checklist ? KeyboardShortcut("l", modifiers: [.command, .shift]) : nil)
        }
        Divider()
        Button("Increase Indent") { controller.indentText(by: 1) }
        Button("Decrease Indent") { controller.indentText(by: -1) }
    }
}

/// Opens the addresses the selected text links to, which are named so that nobody is taken somewhere unexpected.
struct TextLinkItems: View {
    let links: [URL]
    @Environment(\.openURL) private var openURL

    /// Links come from board files too: only web addresses are offered.
    @MainActor
    static func links(_ controller: CanvasController) -> [URL] {
        var seen: Set<URL> = []
        return controller.textLinks.compactMap(WebAddress.url).filter { seen.insert($0).inserted }
    }

    var body: some View {
        ForEach(links, id: \.self) { url in
            Button("Open \(url.host() ?? url.absoluteString)") { openURL(url) }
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
struct TextFormatItems: View {
    let board: BoardContext

    private var controller: CanvasController { board.controller }

    var body: some View {
        let values = SelectionValues(controller)
        Group {
            TextStyleToggles(controller: controller, values: values)
            Divider()
            Menu("Text Style") {
                TextStyleItems(model: board.model) { style in controller.setTextStyle { $0 = style } }
            }
            Menu("Font") { FontItems(controller: controller, values: values) }
            Menu("Size") { SizeItems(controller: controller, values: values, hasShortcuts: true) }
            Menu("Text Color") { TextColorItems(controller: controller, values: values) }
            Menu("Highlight") { HighlightItems(controller: controller, values: values) }
            Menu("List") { ListItems(controller: controller, values: values, hasShortcuts: true) }
            Divider()
        }
        .disabled(values.textStyles.isEmpty)
        Button("Add Link…") { board.panels.linkingText = true }
            .keyboardShortcut("k")
            .disabled(controller.typing?.canLink != true)
        let links = TextLinkItems.links(controller)
        Menu("Open Link") { TextLinkItems(links: links) }.disabled(links.isEmpty)
    }
}
