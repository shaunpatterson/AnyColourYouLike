#if canImport(UIKit)
    import AnyColourCore
    import SwiftUI
    import UIKit

    /// A UIKit text view rather than SwiftUI's `TextEditor`, which cannot leave room for list markers, grow with
    /// its text, or say that Return and Delete mean something else at the start of a list line.
    struct RichTextView: UIViewRepresentable {
        let session: TextSession
        let shown: RichText
        let typing: TextStyle
        let scale: Double
        /// Room across for the text, in board units.
        let across: Double
        let minimumHeight: Double
        let finish: () -> Void

        func makeUIView(context _: Context) -> RichTextUIView { RichTextUIView(session: session, finish: finish) }

        func updateUIView(_ view: RichTextUIView, context _: Context) {
            view.show(shown, typing: typing, across: across, scale: scale)
        }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: RichTextUIView, context _: Context) -> CGSize? {
            let width = proposal.width ?? uiView.frame.width
            guard width.isFinite else { return nil }
            return CGSize(width: width, height: max(minimumHeight, uiView.height(forWidth: width)))
        }
    }

    final class RichTextUIView: UITextView, UITextViewDelegate {
        private let session: TextSession
        private let typesetting: TextTypesetting
        private let finish: () -> Void
        private lazy var tick = UITapGestureRecognizer(target: self, action: #selector(tickLine(_:)))
        /// Set while the board's words are put into the view, which is not the person moving the cursor.
        private var isShowing = false

        /// The board has undo of its own.
        override var undoManager: UndoManager? { nil }

        override var keyCommands: [UIKeyCommand]? {
            let commands = [
                UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(end)),
                UIKeyCommand(input: "\t", modifierFlags: .shift, action: #selector(moveOut)),
            ]
            for command in commands { command.wantsPriorityOverSystemBehavior = true }
            return commands
        }

        init(session: TextSession, finish: @escaping () -> Void) {
            (self.session, self.finish) = (session, finish)
            typesetting = TextTypesetting(session: session)
            super.init(frame: .zero, textContainer: typesetting.container)
            backgroundColor = .clear
            isScrollEnabled = false
            textContainerInset = .zero
            contentMode = .redraw
            delegate = self
            accessibilityIdentifier = "textEditor"
            accessibilityLabel = "Text"
            addGestureRecognizer(tick)
            session.onEnding = { [weak self] in self?.finishComposing() }
        }

        private func finishComposing() {
            guard markedTextRange != nil else { return }
            unmarkText()
            typesetting.typed(caret: selectedRange.location)
        }

        /// UIKit makes the cursor as high as the font says, which leaves out how far the board is zoomed.
        override func caretRect(for position: UITextPosition) -> CGRect {
            var caret = super.caretRect(for: position)
            let line = typesetting.line(at: offset(from: beginningOfDocument, to: position))
            if line.height > 0 { (caret.origin.y, caret.size.height) = (line.top, line.height) }
            return caret
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { nil }

        func height(forWidth width: Double) -> Double { typesetting.height(forWidth: width) }

        func show(_ rich: RichText, typing: TextStyle, across: Double, scale: Double) {
            // Letters still being composed belong to the input method.
            guard markedTextRange == nil else { return }
            isShowing = true
            defer { isShowing = false }
            let caret = session.selection
            if typesetting.show(rich, next: typing, caret: caret.lowerBound, width: across, scale: scale)
                || selectedRange != NSRange(caret)
            {
                selectedRange = NSRange(caret.clamped(to: 0..<rich.length))
            }
            typingAttributes = typesetting.typing
            tintColor = typesetting.typing[.foregroundColor] as? UIColor
            setNeedsDisplay()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // SwiftUI is in the middle of an update here, and freezes if the focus moves before it is done.
            if window != nil { Task { becomeFirstResponder() } }
        }

        override func draw(_ rect: CGRect) {
            super.draw(rect)
            if let context = UIGraphicsGetCurrentContext() { typesetting.drawMarkers(in: context) }
        }

        // MARK: Typing

        func textViewDidChange(_: UITextView) {
            if markedTextRange == nil { typesetting.typed(caret: selectedRange.location) }
        }

        func textViewDidChangeSelection(_: UITextView) {
            guard !isShowing, markedTextRange == nil else { return }
            typesetting.selected(selectedRange)
            // UIKit has just taken the style of the next letter from the one before it.
            typingAttributes = typesetting.typing
        }

        func textView(_: UITextView, shouldChangeTextIn _: NSRange, replacementText text: String) -> Bool {
            switch text {
            case "\n": !(session.endsName() || session.returnKey())
            case "\t": !(session.endsName() || session.tabKey(back: false))
            default: true
            }
        }

        override func deleteBackward() {
            if markedTextRange != nil || !session.deleteKey() { super.deleteBackward() }
        }

        @objc
        private func moveOut() { _ = session.tabKey(back: true) }

        @objc
        private func end() { finish() }

        // MARK: Checklists

        override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            if gesture === tick { return typesetting.checkBox(at: gesture.location(in: self)) != nil }
            return super.gestureRecognizerShouldBegin(gesture)
        }

        @objc
        private func tickLine(_ gesture: UITapGestureRecognizer) {
            if let line = typesetting.checkBox(at: gesture.location(in: self)) { session.toggleCheck(line: line) }
        }
    }
#endif
