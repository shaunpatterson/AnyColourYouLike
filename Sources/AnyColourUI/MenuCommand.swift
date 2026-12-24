import AnyColourCore
import SwiftUI

/// One thing a menu can do.
///
/// Menus are described rather than built from buttons, so that Find a Tool can read the same description: a command
/// added to a menu can be found from then on. The names follow SwiftUI's.
@MainActor
struct MenuCommand {
    let title: String
    let icon: String?
    let run: () -> Void
    private(set) var shortcut: KeyboardShortcut?
    private(set) var identifier = ""
    private(set) var hint = ""
    private(set) var role: ButtonRole?
    private(set) var isEnabled = true
    /// Whether it is ticked, for a command that is a choice.
    private(set) var state: Shared<Bool>?

    init(_ title: String, run: @escaping () -> Void) {
        (self.title, self.icon, self.run) = (title, nil, run)
    }

    init(_ title: String, systemImage: String, run: @escaping () -> Void) {
        (self.title, self.icon, self.run) = (title, systemImage, run)
    }

    private func with(_ change: (inout Self) -> Void) -> Self {
        var copy = self
        change(&copy)
        return copy
    }

    func keyboardShortcut(_ key: KeyEquivalent) -> Self { keyboardShortcut(KeyboardShortcut(key)) }
    func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers) -> Self {
        keyboardShortcut(KeyboardShortcut(key, modifiers: modifiers))
    }
    func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> Self { with { $0.shortcut = shortcut } }
    func accessibilityIdentifier(_ identifier: String) -> Self { with { $0.identifier = identifier } }
    func accessibilityHint(_ hint: String) -> Self { with { $0.hint = hint } }
    func destructive() -> Self { with { $0.role = .destructive } }
    func ticked(_ on: Bool) -> Self { ticked(.one(on)) }
    func ticked(_ state: Shared<Bool>) -> Self { with { $0.state = state } }
    func disabled(_ disabled: Bool) -> Self { with { if disabled { $0.isEnabled = false } } }
}

/// A menu within a menu. What is in it is only worked out when it is wanted.
@MainActor
struct SubMenu {
    let title: String
    let icon: String?
    let entries: () -> [MenuEntry]
    private(set) var isEnabled = true

    init(_ title: String, @MenuBuilder entries: @escaping () -> [MenuEntry]) {
        (self.title, self.icon, self.entries) = (title, nil, entries)
    }

    init(_ title: String, systemImage: String, @MenuBuilder entries: @escaping () -> [MenuEntry]) {
        (self.title, self.icon, self.entries) = (title, systemImage, entries)
    }

    func disabled(_ disabled: Bool) -> Self {
        var copy = self
        if disabled { copy.isEnabled = false }
        return copy
    }
}

/// Commands that belong together, set apart from the rest.
@MainActor
struct MenuSection {
    let title: String
    let entries: [MenuEntry]
    private(set) var isEnabled = true

    init(_ title: String, @MenuBuilder entries: () -> [MenuEntry]) { (self.title, self.entries) = (title, entries()) }
    init(@MenuBuilder entries: () -> [MenuEntry]) { self.init("", entries: entries) }

    func disabled(_ disabled: Bool) -> Self {
        var copy = self
        if disabled { copy.isEnabled = false }
        return copy
    }
}

@MainActor
enum MenuEntry {
    case command(MenuCommand)
    case menu(SubMenu)
    case section(MenuSection)
    /// Says how things stand, and does nothing.
    case note(String)
}

@MainActor
@resultBuilder
enum MenuBuilder {
    static func buildExpression(_ command: MenuCommand) -> [MenuEntry] { [.command(command)] }
    static func buildExpression(_ menu: SubMenu) -> [MenuEntry] { [.menu(menu)] }
    static func buildExpression(_ section: MenuSection) -> [MenuEntry] { [.section(section)] }
    static func buildExpression(_ note: String) -> [MenuEntry] { [.note(note)] }
    static func buildExpression(_ entries: [MenuEntry]) -> [MenuEntry] { entries }
    static func buildExpression(_ content: some MenuContent) -> [MenuEntry] { content.entries }
    static func buildBlock(_ parts: [MenuEntry]...) -> [MenuEntry] { parts.flatMap(\.self) }
    static func buildOptional(_ part: [MenuEntry]?) -> [MenuEntry] { part ?? [] }
    static func buildEither(first: [MenuEntry]) -> [MenuEntry] { first }
    static func buildEither(second: [MenuEntry]) -> [MenuEntry] { second }
    static func buildArray(_ parts: [[MenuEntry]]) -> [MenuEntry] { parts.flatMap(\.self) }
    static func buildLimitedAvailability(_ part: [MenuEntry]) -> [MenuEntry] { part }
}

/// A set of commands, which is also a view of them.
@MainActor
protocol MenuContent: View {
    @MenuBuilder var entries: [MenuEntry] { get }
}

extension MenuContent {
    var body: some View { MenuEntries(entries: entries) }
}

struct MenuEntries: View {
    let entries: [MenuEntry]

    var body: some View {
        ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
            switch entry {
            case .command(let command): CommandButton(command: command)
            case .menu(let menu): SubMenuView(menu: menu)
            case .section(let section): SectionView(section: section)
            case .note(let text): Text(text)
            }
        }
    }
}

private struct SectionView: View {
    let section: MenuSection

    var body: some View {
        Group {
            if section.title.isEmpty {
                Section { MenuEntries(entries: section.entries) }
            } else {
                Section(section.title) { MenuEntries(entries: section.entries) }
            }
        }
        .disabled(!section.isEnabled)
    }
}

private struct SubMenuView: View {
    let menu: SubMenu

    var body: some View {
        Group {
            if let icon = menu.icon {
                Menu(menu.title, systemImage: icon) { SubMenuItems(menu: menu) }
            } else {
                Menu(menu.title) { SubMenuItems(menu: menu) }
            }
        }
        .disabled(!menu.isEnabled)
    }
}

/// A view of its own, so that a change to what is in the menu does not redraw the one it is in.
private struct SubMenuItems: View {
    let menu: SubMenu

    var body: some View { MenuEntries(entries: menu.entries()) }
}

private struct CommandButton: View {
    let command: MenuCommand

    var body: some View {
        control
            .keyboardShortcut(command.shortcut)
            .disabled(!command.isEnabled)
            .accessibilityHint(command.hint)
            .accessibilityIdentifier(command.identifier)
    }

    @ViewBuilder private var control: some View {
        if let state = command.state {
            Toggle(isOn: Binding(get: { state.value ?? false }, set: { _ in command.run() })) {
                label
                if state == .mixed { Text("Mixed") }
            }
        } else {
            Button(role: command.role, action: command.run) { label }
        }
    }

    @ViewBuilder private var label: some View {
        if let icon = command.icon { Label(command.title, systemImage: icon) } else { Text(command.title) }
    }
}
