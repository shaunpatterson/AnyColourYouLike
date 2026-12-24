import Foundation

/// What is made of the words picked, and going back to where they are from.
public extension CanvasController {
    /// View points: lines lower than this are hard to make out.
    private static let readableLine = 6.0

    private var passageLink: PassageLink? {
        guard !isReading, let session = openPage?.session, let passage else { return nil }
        return PassageLink(item: session.page, asset: session.asset, page: session.number ?? 1, lines: passage.lines)
    }

    /// Whether the words picked are highlighted already, at least in part.
    var isPassageHighlighted: Bool { passageLink.map { !editor.highlights(on: $0).isEmpty } ?? false }

    /// Highlights the words picked, or takes the highlight off them.
    func highlightPassage() {
        guard let link = passageLink else { return }
        let marks = editor.highlights(on: link)
        if marks.isEmpty { editor.highlight(link) } else { editor.removeHighlights(marks) }
        passages?.outcome = marks.isEmpty ? .highlighted : .unhighlighted
    }

    /// Puts the words picked on a note beside the page, which remembers where they are from. Returns the note.
    @discardableResult
    func makeNoteFromPassage() -> UUID? {
        guard let link = passageLink, let passage else { return nil }
        let note = editor.addNote(styles.writing(passage.text), quoting: link)
        // More words may be wanted from the same page.
        editor.selection = []
        passages?.pick = nil
        passages?.outcome = .noted
        return note
    }

    // MARK: Going back

    /// Scrolls to the words a note was made from and shows them for a moment. False when their page is gone.
    @discardableResult
    func goToSource(of id: UUID, viewWidth: Double, viewHeight: Double) -> Bool {
        guard let item = editor.item(id), let link = item.quoted, let page = editor.sourcePage(of: item),
            let place = PagePlacement(page), case .picture(let picture) = page.content
        else { return false }
        endPickingWords()
        editingItem = nil
        let lines = link.isFrom(picture) ? link.lines.compactMap(place.visible) : []
        let shown = lines.isEmpty ? [place.frame] : lines
        let boxes = shown.map(place.bounds)
        if let lowest = lines.map(\.height).min(), lowest * viewport.zoom < Self.readableLine {
            viewport.show(page.bounds, viewWidth: viewWidth, viewHeight: viewHeight)
        }
        let area = boxes.dropFirst().reduce(boxes[0]) { $0.union($1) }
        let inView = Rect(viewport.origin, viewport.toBoard(Point(x: viewWidth, y: viewHeight)))
        if !inView.encloses(area) {
            // In the middle, clear of what lies along the edges, unless it is too long for that.
            viewport.origin = area.center - Point(x: viewWidth / 2 / viewport.zoom, y: viewHeight / 2 / viewport.zoom)
            viewport.bringIntoView(area, viewWidth: viewWidth, viewHeight: viewHeight)
        }
        // Even where the words are is not to be given away.
        let covers = closedCovers(over: page)
        let seen = zip(shown, boxes).filter { _, box in !covers.contains { $0.overlap(with: box) > 0 } }
            .map { place.corners($0.0) }
        spotlight = seen.isEmpty ? nil : Spotlight(marks: seen)
        return true
    }
}
