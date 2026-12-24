import AnyColourCore
import SwiftUI

// Keys as menus show them, as VoiceOver says them, and as SwiftUI wants them.

extension Keystroke {
    /// In the order of Apple's menus.
    var symbols: String {
        let held = [(control, "⌃"), (option, "⌥"), (shift, "⇧"), (command, "⌘")].filter(\.0).map(\.1).joined()
        return held + (key.special?.symbol ?? key.letter)
    }

    var words: String {
        let held = [(control, "Control"), (option, "Option"), (shift, "Shift"), (command, "Command")]
        let last = key.special?.rawValue.capitalized ?? Self.signs[key.letter] ?? key.letter
        let name = [.up, .down, .left, .right].contains(key.special) ? "\(last) Arrow" : last
        return (held.filter(\.0).map(\.1) + [key.special == .enter ? "Return" : name]).joined(separator: " ")
    }

    /// VoiceOver passes over most signs.
    private static let signs = [
        ".": "Period", ",": "Comma", ";": "Semicolon", ":": "Colon", "'": "Apostrophe", "\"": "Quotation Mark",
        "/": "Slash", "\\": "Backslash", "|": "Vertical Bar", "[": "Left Bracket", "]": "Right Bracket",
        "(": "Left Parenthesis", ")": "Right Parenthesis", "{": "Left Brace", "}": "Right Brace",
        "-": "Minus", "_": "Underscore", "+": "Plus", "=": "Equals", "*": "Asterisk", "`": "Grave Accent",
        "~": "Tilde", "!": "Exclamation Mark", "?": "Question Mark", "@": "At Sign", "#": "Number Sign",
        "$": "Dollar Sign", "%": "Percent", "^": "Caret", "&": "Ampersand", "<": "Less Than", ">": "Greater Than",
    ]
}

private extension Keystroke.Key {
    var special: Keystroke.Special? { if case .special(let special) = self { special } else { nil } }
    var letter: String { if case .character(let letter) = self { letter.uppercased() } else { "" } }
}

private extension Keystroke.Special {
    var symbol: String {
        switch self {
        case .up: "↑"
        case .down: "↓"
        case .left: "←"
        case .right: "→"
        case .enter: "↩"
        case .delete: "⌫"
        case .escape: "⎋"
        case .tab: "⇥"
        case .space: "Space"
        }
    }

    var equivalent: KeyEquivalent {
        switch self {
        case .up: .upArrow
        case .down: .downArrow
        case .left: .leftArrow
        case .right: .rightArrow
        case .enter: .return
        case .delete: .delete
        case .escape: .escape
        case .tab: .tab
        case .space: .space
        }
    }
}

extension Keystroke {
    init(_ shortcut: KeyboardShortcut) {
        let special = Special.allCases.first { $0.equivalent == shortcut.key }
        let held = shortcut.modifiers
        self.init(
            special.map(Key.special) ?? .character(shortcut.key.character), command: held.contains(.command),
            shift: held.contains(.shift), option: held.contains(.option), control: held.contains(.control))
    }
}

extension KeyboardShortcut {
    init(_ keystroke: Keystroke) {
        let held: [(Bool, EventModifiers)] = [
            (keystroke.command, .command), (keystroke.shift, .shift), (keystroke.option, .option),
            (keystroke.control, .control),
        ]
        let equivalent: KeyEquivalent =
            switch keystroke.key {
            case .special(let special): special.equivalent
            case .character(let character): KeyEquivalent(character)
            }
        // It was pressed on this very keyboard, so nothing is to be moved to where another layout has it.
        self.init(
            equivalent, modifiers: held.reduce(into: []) { if $1.0 { $0.formUnion($1.1) } }, localization: .custom)
    }
}
