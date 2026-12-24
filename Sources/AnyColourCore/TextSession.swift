import Foundation
import Observation

/// Typing into one item: where the cursor is, and what the next letter will look like.
///
/// The words themselves stay on the board, so that whatever else changes them shows up in the text view at once.
@Observable
public final class TextSession {
    public let item: UUID
    private let editor: Editor
    /// Selected characters, in UTF-16 units; empty when there is only a cursor.
    public private(set) var selection: Range<Int>
    /// Chosen with nothing selected, for what is typed next.
    private var nextStyle: TextStyle?
    /// Called just before typing ends, for the text view to hand over letters still being composed.
    @ObservationIgnored public var onEnding: (() -> Void)?
    /// What Return does in the name of a node, which is one line. `nil` for all other text.
    @ObservationIgnored var onReturn: (() -> Bool)?

    init(editor: Editor, item: UUID) {
        (self.editor, self.item) = (editor, item)
        let end = editor.item(item)?.content.richText?.length ?? 0
        selection = end..<end
    }

    /// The words as they are now. Empty once the item is gone.
    public var content: RichText { editor.item(item)?.content.richText ?? RichText("") }

    private var place: Range<Int> { selection.clamped(to: 0..<content.length) }

    private var isAtLineStart: Bool { selection.isEmpty && content.lineStarts.contains(place.lowerBound) }

    // MARK: What is selected

    /// Styles in use where the cursor or selection is.
    public var styles: [TextStyle] { nextStyle.map { [$0] } ?? content.styles(in: place) }

    /// The style of the next letter typed.
    public var typingStyle: TextStyle { nextStyle ?? content.styles(in: place.lowerBound..<place.lowerBound)[0] }

    public var lists: [TextLine.List] { content.lines(in: place).compactMap { content.line($0).list } }

    public var links: [String] { content.links(in: place) }

    /// The words selected; a link that is only touched counts whole.
    private var linked: Range<Int> {
        guard place.isEmpty else { return place }
        let touched = content.spans.first { $0.format.link != nil && $0.range.contains(place.lowerBound) }
        return touched?.range ?? place
    }

    /// Whether there is anything a link could be put on.
    public var canLink: Bool { !linked.isEmpty }

    // MARK: From the text view

    /// The cursor moved. `text` is what the text view holds: until it has reported a change, its places are not ours.
    public func select(_ range: Range<Int>, in text: String) {
        guard range != selection, text.utf16.elementsEqual(content.text.utf16) else { return }
        (selection, nextStyle) = (range, nil)
    }

    /// The text view changed its words by typing, dictation, correction or pasting.
    public func edited(_ text: String, caret: Int) {
        let format = nextStyle.map { TextFormat($0, over: content.style, link: nil) }
        change { $0.setText(text, caret: caret, format: format) }
        (selection, nextStyle) = (caret..<caret, nil)
    }

    /// Puts words where the cursor is, in place of any selected.
    func insert(_ words: String) {
        // Letters still being composed come first.
        onEnding?()
        let (text, range) = (content.text, place)
        let from = text.utf16.index(text.startIndex, offsetBy: range.lowerBound)
        let to = text.utf16.index(from, offsetBy: range.count)
        edited(text.replacingCharacters(in: from..<to, with: words), caret: range.lowerBound + words.utf16.count)
    }

    /// Return or Tab in the name of a node ends it. `false` means that the key does what it always does.
    public func endsName() -> Bool { onReturn?() ?? false }

    /// Return on an empty line of a list leaves the list. `false` means the line break is still to be typed.
    public func returnKey() -> Bool {
        let (rich, caret) = (content, place.lowerBound)
        let isEmpty = isAtLineStart && (caret == rich.length || rich.unit(at: caret) == RichText.lineBreak)
        return isEmpty && stepOut(of: rich.lines(in: place).lowerBound)
    }

    /// Delete at the start of a list line takes away its marker, not the line break before it.
    public func deleteKey() -> Bool { isAtLineStart && stepOut(of: content.lines(in: place).lowerBound) }

    /// Tab moves the lines of a list in or out. Elsewhere it is a character.
    public func tabKey(back: Bool) -> Bool {
        guard lists.contains(where: { $0 != .plain }) else { return back }
        indent(by: back ? -1 : 1)
        return true
    }

    private func stepOut(of index: Int) -> Bool {
        let line = content.line(index)
        guard line.level > 0 || line.list != .plain else { return false }
        change { rich in
            if line.level > 0 {
                rich.indent(by: -1, lines: index...index)
            } else {
                rich.setList(.plain, lines: index...index)
            }
        }
        return true
    }

    // MARK: Formatting

    public func restyle(_ body: (inout TextStyle) -> Void) {
        if place.isEmpty, content.length > 0 {
            var style = typingStyle
            body(&style)
            nextStyle = style
        } else {
            change { $0.restyle(place, body) }
        }
    }

    public func setList(_ list: TextLine.List) { change { $0.setList(list, lines: $0.lines(in: place)) } }

    public func indent(by levels: Int) { change { $0.indent(by: levels, lines: $0.lines(in: place)) } }

    public func toggleCheck(line: Int) { change { $0.toggleCheck(line: line) } }

    /// Links the selected words. `false` when `address` is not a web address; an empty one takes the link away.
    public func setLink(_ address: String) -> Bool {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = WebAddress.url(trimmed)?.absoluteString
        guard trimmed.isEmpty || url.map({ $0.utf8.count <= TextFormat.linkLimit }) == true else { return false }
        change { $0.setLink(url, in: linked) }
        return true
    }

    /// Every change is part of the undo step for the whole session, also after an undo in the middle of it.
    private func change(_ body: (inout RichText) -> Void) {
        editor.beginTransaction()
        editor.updateText(of: item, body)
    }
}
