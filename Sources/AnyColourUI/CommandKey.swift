import AnyColourCore
import SwiftUI

/// The key of a command, wherever the command can be given.
struct CommandKey: Equatable {
    enum Rule {
        case changeable
        /// The system's own, which works without us too.
        case fixed
        /// For what comes from the person's own boards, and for a second place where a key would act twice.
        case never
    }

    /// What the choice of a key is kept under, so it must stay the same when the command is renamed. People see it in
    /// the list of shortcuts.
    let name: String
    let standard: KeyboardShortcut?
    var rule = Rule.changeable
    /// Whether another command has the same standard key, and this is its turn.
    var givesWay = false

    init(_ name: String, _ standard: KeyboardShortcut?) { (self.name, self.standard) = (name, standard) }

    var command: KeyedCommand {
        KeyedCommand(name: name, standard: standard.map(Keystroke.init), isFixed: rule == .fixed)
    }
}

/// Commands that have a button of their own besides the menus.
extension CommandKey {
    static let undo = Self("Undo", KeyboardShortcut("z"))
    static let redo = Self("Redo", KeyboardShortcut("z", modifiers: [.command, .shift]))
    static let find = Self("Find on Board…", KeyboardShortcut("f"))
    static let outline = Self("Show or Hide Outline", KeyboardShortcut("o", modifiers: [.command, .option]))
    static let addNote = Self("Outline: Add Note", KeyboardShortcut("n", modifiers: [.command, .option]))
    static let addFrame = Self("Outline: Add Frame", KeyboardShortcut("f", modifiers: [.command, .option]))
    static let moveEarlier = Self(
        "Outline: Move Earlier", KeyboardShortcut(.upArrow, modifiers: [.command, .option]))
    static let moveLater = Self("Outline: Move Later", KeyboardShortcut(.downArrow, modifiers: [.command, .option]))
    static let moveToFrame = Self("Outline: Move to Frame…", KeyboardShortcut("m", modifiers: [.command, .shift]))
    static let connect = Self("Outline: Connect to…", KeyboardShortcut("l", modifiers: [.command, .option]))
    /// The canvas listens for these two itself.
    static let followLine = Self("Outline: Follow Line", KeyboardShortcut("j", modifiers: []))
    static let followLineBack = Self("Outline: Follow Line Back", KeyboardShortcut("j", modifiers: .shift))

    /// In no menu, but only in the Format panel while it is open.
    static let addChild = fixed("Add Child Topic", KeyboardShortcut(.return, modifiers: .command))
    static let addSibling = fixed("Add Sibling Topic", KeyboardShortcut(.return, modifiers: [.command, .option]))

    private static func fixed(_ name: String, _ standard: KeyboardShortcut) -> Self {
        var key = Self(name, standard)
        key.rule = .fixed
        return key
    }
}

extension View {
    /// The key a command has now, on a button outside the menus.
    func keyboardShortcut(for key: CommandKey) -> some View { modifier(ChosenKey(key: key)) }
}

/// A view of its own, so that a new key redraws the button alone.
private struct ChosenKey: ViewModifier {
    let key: CommandKey

    func body(content: Content) -> some View { content.keyboardShortcut(KeyStore.shared.shortcut(for: key)) }
}
