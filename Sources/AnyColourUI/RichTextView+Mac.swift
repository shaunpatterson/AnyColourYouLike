#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI

    /// An AppKit text view rather than SwiftUI's `TextEditor`, which cannot leave room for list markers, grow with
    /// its text, or say that Return and Delete mean something else at the start of a list line.
    struct RichTextView: NSViewRepresentable {
        let session: TextSession
        let shown: RichText
        let typing: TextStyle
        let scale: Double
        /// Room across for the text, in board units.
        let across: Double
        let minimumHeight: Double
        let finish: () -> Void

        func makeNSView(context _: Context) -> RichTextNSView { RichTextNSView(session: session, finish: finish) }

        func updateNSView(_ view: RichTextNSView, context _: Context) {
            view.show(shown, typing: typing, across: across, scale: scale)
        }

        func sizeThatFits(_ proposal: ProposedViewSize, nsView: RichTextNSView, context _: Context) -> CGSize? {
            let width = proposal.width ?? nsView.frame.width
            guard width.isFinite else { return nil }
            return CGSize(width: width, height: max(minimumHeight, nsView.text.height(forWidth: width)))
        }
    }

    final class RichTextNSView: NSTextView, NSTextViewDelegate {
        let session: TextSession
        let text: TextTypesetting
        private let finish: () -> Void
        /// Set while the board's words are put into the view, which is not the person moving the cursor.
        private var isShowing = false

        init(session: TextSession, finish: @escaping () -> Void) {
            (self.session, self.finish) = (session, finish)
            text = TextTypesetting(session: session)
            super.init(frame: .zero, textContainer: text.container)
            drawsBackground = false
            isRichText = false
            delegate = self
            usesFontPanel = false
            // The board has undo of its own.
            allowsUndo = false
            textContainerInset = .zero
            isVerticallyResizable = false
            isHorizontallyResizable = false
            setAccessibilityIdentifier("textEditor")
            setAccessibilityLabel("Text")
            session.onEnding = { [weak self] in self?.finishComposing() }
        }

        private func finishComposing() {
            guard hasMarkedText() else { return }
            unmarkText()
            text.typed(caret: selectedRange().location)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { nil }

        func show(_ rich: RichText, typing: TextStyle, across: Double, scale: Double) {
            // Letters still being composed belong to the input method.
            guard !hasMarkedText() else { return }
            isShowing = true
            defer { isShowing = false }
            let caret = session.selection
            if text.show(rich, next: typing, caret: caret.lowerBound, width: across, scale: scale)
                || selectedRange() != NSRange(caret)
            {
                setSelectedRange(NSRange(caret.clamped(to: 0..<rich.length)))
            }
            typingAttributes = text.typing
            insertionPointColor = (text.typing[.foregroundColor] as? NSColor) ?? .textColor
            needsDisplay = true
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.makeFirstResponder(self)
        }

        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            if let context = NSGraphicsContext.current?.cgContext { text.drawMarkers(in: context) }
        }

        // MARK: Typing

        override func didChangeText() {
            super.didChangeText()
            if !hasMarkedText() { text.typed(caret: selectedRange().location) }
        }

        override func setSelectedRanges(
            _ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool
        ) {
            super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
            if !isShowing, !hasMarkedText() { text.selected(selectedRange()) }
        }

        func textView(_: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(insertNewline(_:)): session.endsName() || session.returnKey()
            case #selector(deleteBackward(_:)): session.deleteKey()
            case #selector(insertTab(_:)): session.endsName() || session.tabKey(back: false)
            case #selector(insertBacktab(_:)): session.tabKey(back: true)
            case #selector(cancelOperation(_:)): end()
            default: false
            }
        }

        private func end() -> Bool {
            finish()
            return true
        }

        override func mouseDown(with event: NSEvent) {
            if let line = text.checkBox(at: convert(event.locationInWindow, from: nil)) {
                session.toggleCheck(line: line)
            } else {
                super.mouseDown(with: event)
            }
        }
    }
#endif
