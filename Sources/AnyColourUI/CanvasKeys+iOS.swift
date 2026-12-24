#if canImport(UIKit)
    import AnyColourCore
    import UIKit

    /// The keys of a hardware keyboard. What each one does is decided by `CanvasController`.
    extension CanvasUIView {
        /// "Follow Line" has its letter in the menus, as the tools have.
        var boardKeys: [UIKeyCommand] {
            let arrows = [
                UIKeyCommand.inputLeftArrow, UIKeyCommand.inputRightArrow, UIKeyCommand.inputUpArrow,
                UIKeyCommand.inputDownArrow,
            ]
            let nudges: [UIKeyModifierFlags] = [[], .shift, .alternate, [.shift, .alternate]]
            return arrows.flatMap { input in nudges.map { boardKey(input, $0) } }
                + ["\r", UIKeyCommand.inputDelete].map { boardKey($0, []) }
        }

        private func boardKey(_ input: String, _ modifiers: UIKeyModifierFlags) -> UIKeyCommand {
            let command = UIKeyCommand(input: input, modifierFlags: modifiers, action: #selector(pressed(_:)))
            // Otherwise the arrows move the system's focus.
            command.wantsPriorityOverSystemBehavior = true
            return command
        }

        @objc
        private func pressed(_ command: UIKeyCommand) {
            if let key = CanvasKey(command) { model.press(key) }
        }

        /// Takes the keys when asked to, and when typing on the board ends, unless something else has them by then.
        func follow(_ next: CanvasFocus) {
            guard next != focus else { return }
            let isAsked = next.asked != focus.asked
            let hasTyped = focus.isTyping && !next.isTyping
            (focus, keysAreElsewhere) = (next, next.isInOutline)
            // The pens show only while the ink view has the keys, and that passes these on.
            guard isAsked || hasTyped && !next.isInOutline, controller.tool != .pen else { return }
            // SwiftUI freezes if the focus moves before its update is done.
            Task { [weak self] in
                guard let self, let window, controller.editingItem == nil else { return }
                let holder = Self.holder(in: window)
                if isAsked || holder == nil || holder is RichTextUIView { becomeFirstResponder() }
            }
        }

        private static func holder(in view: UIView) -> UIView? {
            view.isFirstResponder ? view : view.subviews.lazy.compactMap(holder).first
        }
    }

    @MainActor
    private extension CanvasKey {
        init?(_ command: UIKeyCommand) {
            let (shift, option) = (command.modifierFlags.contains(.shift), command.modifierFlags.contains(.alternate))
            switch command.input {
            case UIKeyCommand.inputLeftArrow: self = .arrow(.left, shift: shift, option: option)
            case UIKeyCommand.inputRightArrow: self = .arrow(.right, shift: shift, option: option)
            case UIKeyCommand.inputUpArrow: self = .arrow(.up, shift: shift, option: option)
            case UIKeyCommand.inputDownArrow: self = .arrow(.down, shift: shift, option: option)
            case "\r": self = .enter
            case UIKeyCommand.inputDelete: self = .delete
            default: return nil
            }
        }
    }
#endif
