import AnyColourCore
import SwiftUI

/// Takes every key while a new one is being chosen, before a menu or a button can.
struct KeyCapture: PlatformViewRepresentable {
    let session: KeysSession

    #if canImport(AppKit)
        func makeNSView(context _: Context) -> KeyCaptureView { KeyCaptureView(session: session) }
        func updateNSView(_: KeyCaptureView, context _: Context) {
            // It has nothing to show.
        }
    #else
        func makeUIView(context _: Context) -> KeyCaptureView { KeyCaptureView(session: session) }
        func updateUIView(_: KeyCaptureView, context _: Context) {
            // It has nothing to show.
        }
    #endif
}

final class KeyCaptureView: PlatformView {
    private let session: KeysSession

    init(session: KeysSession) {
        self.session = session
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    /// SwiftUI may be in the middle of an update when the keys go elsewhere.
    private func stop() { Task { [session] in session.stop() } }

    #if canImport(AppKit)
        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            Task { [weak self] in
                guard let self else { return }
                window?.makeFirstResponder(self)
            }
        }

        override func resignFirstResponder() -> Bool {
            stop()
            return super.resignFirstResponder()
        }

        override func keyDown(with event: NSEvent) {
            let keys = event.keystrokes
            if keys.first?.movesFocus == true {
                window?.selectNextKeyView(self)
            } else {
                session.press(keys)
            }
        }

        /// Keys with Command are offered here first, and to the menus only if nobody takes them.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard event.type == .keyDown, window?.firstResponder === self else { return false }
            session.press(event.keystrokes)
            return true
        }
    #else
        override var canBecomeFirstResponder: Bool { true }

        /// Nothing is typed here, so the keyboard on the screen stays away.
        override var inputView: UIView? { noKeyboard }
        private let noKeyboard = UIView(frame: .zero)

        override func didMoveToWindow() {
            super.didMoveToWindow()
            Task { [weak self] in
                if self?.window != nil { self?.becomeFirstResponder() }
            }
        }

        override func resignFirstResponder() -> Bool {
            stop()
            return super.resignFirstResponder()
        }

        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            for key in presses.compactMap(\.key) {
                guard let keys = key.keystrokes else { continue }
                if keys.first?.movesFocus == true {
                    super.pressesBegan(presses, with: event)
                } else {
                    session.press(keys)
                }
            }
        }
    #endif
}

private extension Keystroke {
    /// Tab goes on to the next control, so that nobody without a pointer is stuck here.
    var movesFocus: Bool { key == .special(.tab) && isBare && !option }

    /// These keys, and with Shift also the sign they then write: Shift-Command-= is Command-+ too.
    func also(_ shifted: Key?) -> [Self] {
        guard shift, let shifted, shifted != key else { return [self] }
        return [self, Self(shifted, command: command, option: option, control: control)]
    }
}

#if canImport(AppKit)
    extension NSEvent {
        /// What was pressed, and other ways to write it. Empty for a key no command can have.
        var keystrokes: [Keystroke] {
            let typed = charactersIgnoringModifiers ?? ""
            if let special = specialKey.flatMap({ Self.specials[$0.rawValue] }) ?? Self.unnamed[typed] {
                return [keystroke(.special(special))]
            }
            // Some layouts have other letters while Command is held, and the menus go by those. What a sign is
            // without Shift only the layout knows.
            let command = modifierFlags.intersection(.command)
            let isSign = typed.lowercased() == typed.uppercased()
            let isKnown = command.isEmpty && !(isSign && modifierFlags.contains(.shift))
            let plain = isKnown ? typed : characters(byApplyingModifiers: command) ?? typed
            let shifted = isSign ? Keystroke.character(typed) : nil
            return Keystroke.character(plain).map { keystroke($0).also(shifted) } ?? []
        }

        private func keystroke(_ key: Keystroke.Key) -> Keystroke {
            let held = modifierFlags
            return Keystroke(
                key, command: held.contains(.command), shift: held.contains(.shift), option: held.contains(.option),
                control: held.contains(.control))
        }

        private static let unnamed: [String: Keystroke.Special] = ["\u{1B}": .escape, " ": .space]
        private static let specials: [Int: Keystroke.Special] = [
            SpecialKey.upArrow.rawValue: .up, SpecialKey.downArrow.rawValue: .down,
            SpecialKey.leftArrow.rawValue: .left, SpecialKey.rightArrow.rawValue: .right,
            SpecialKey.carriageReturn.rawValue: .enter, SpecialKey.enter.rawValue: .enter,
            SpecialKey.newline.rawValue: .enter, SpecialKey.delete.rawValue: .delete,
            SpecialKey.tab.rawValue: .tab, SpecialKey.backTab.rawValue: .tab,
        ]
    }
#else
    extension UIKey {
        /// What was pressed, and other ways to write it. Empty for a key no command can have, and `nil` for one that
        /// is only held down with others.
        var keystrokes: [Keystroke]? {
            if let special = Self.specials[keyCode] { return [keystroke(.special(special))] }
            guard !charactersIgnoringModifiers.isEmpty else { return nil }
            // With Option it writes something else again.
            let shifted = modifierFlags.contains(.alternate) ? nil : Keystroke.character(characters)
            return Keystroke.character(charactersIgnoringModifiers).map { keystroke($0).also(shifted) } ?? []
        }

        private func keystroke(_ key: Keystroke.Key) -> Keystroke {
            let held = modifierFlags
            return Keystroke(
                key, command: held.contains(.command), shift: held.contains(.shift), option: held.contains(.alternate),
                control: held.contains(.control))
        }

        private static let specials: [UIKeyboardHIDUsage: Keystroke.Special] = [
            .keyboardUpArrow: .up, .keyboardDownArrow: .down, .keyboardLeftArrow: .left, .keyboardRightArrow: .right,
            .keyboardReturnOrEnter: .enter, .keypadEnter: .enter, .keyboardDeleteOrBackspace: .delete,
            .keyboardEscape: .escape, .keyboardTab: .tab, .keyboardSpacebar: .space,
        ]
    }
#endif
