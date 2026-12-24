import AnyColourCore
import SwiftUI

/// The keys chosen for commands, which belong to the person and not to a board or a window.
@MainActor
@Observable
final class KeyStore {
    static var shared = KeyStore(defaults: .standard)

    private static let storageKey = "keyChoices"

    private(set) var choices: KeyChoices
    /// While keys are pressed to choose them, none of them does anything else.
    var isCapturing = false

    private let defaults: UserDefaults
    #if canImport(UIKit)
        private let typing = TypingWatch()
    #endif

    init(defaults: UserDefaults) {
        self.defaults = defaults
        choices =
            defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(KeyChoices.self, from: $0) } ?? KeyChoices()
    }

    /// The key a command has, whether or not it works just now.
    func key(for key: CommandKey) -> Keystroke? { choices.key(of: key.command) }

    /// The key that works now, for a menu or a button.
    func shortcut(for key: CommandKey) -> KeyboardShortcut? {
        guard key.rule != .never, !isCapturing, let now = self.key(for: key), !(now.isBare && isTyping) else {
            return nil
        }
        guard now == key.command.standard else { return KeyboardShortcut(now) }
        return key.givesWay ? nil : key.standard
    }

    /// What a pointer resting on a button says.
    func help(for key: CommandKey) -> String {
        self.key(for: key).map { "\(key.name) (\($0.symbols))" } ?? key.name
    }

    /// Whether a letter belongs to a text field. A Mac asks the field before it asks the menus.
    private var isTyping: Bool {
        #if canImport(UIKit)
            typing.isTyping
        #else
            false
        #endif
    }

    /// Changes the choices and keeps them, unless the change is refused.
    func change(_ body: (inout KeyChoices) -> KeyRefusal?) -> KeyRefusal? {
        var next = choices
        if let refusal = body(&next) { return refusal }
        choices = next
        // Names and keys can always be written.
        defaults.set(try? JSONEncoder().encode(next), forKey: Self.storageKey)
        return nil
    }
}

#if canImport(UIKit)
    /// Knows whether text is typed anywhere in the app: every field and text view tells when it gets the keys.
    @MainActor
    @Observable
    private final class TypingWatch {
        private(set) var isTyping = false
        @ObservationIgnored private weak var field: AnyObject?

        init() {
            for name in [UITextField.textDidBeginEditingNotification, UITextView.textDidBeginEditingNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(began(_:)), name: name, object: nil)
            }
            for name in [UITextField.textDidEndEditingNotification, UITextView.textDidEndEditingNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(ended(_:)), name: name, object: nil)
            }
        }

        @objc
        private func began(_ note: Notification) { (field, isTyping) = (note.object as AnyObject, true) }

        /// The next field may have begun before the last one ends.
        @objc
        private func ended(_ note: Notification) {
            if field == nil || field === note.object as AnyObject { isTyping = false }
        }
    }
#endif
