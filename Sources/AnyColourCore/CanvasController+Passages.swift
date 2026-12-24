import Foundation

/// Picking words on one page of a PDF. Nothing of it is kept with the board.
public struct PassageSession {
    /// The words picked, by where the picking began and where it has got to.
    struct Pick: Equatable {
        var anchor, focus: Int

        var range: ClosedRange<Int> { min(anchor, focus)...max(anchor, focus) }
    }

    /// What was last done with the words picked.
    public enum Outcome: Sendable { case copied, highlighted, unhighlighted, noted }

    let page: UUID
    let asset: String
    let number: Int?
    let text: PageText
    var pick: Pick? { didSet { if pick != nil { outcome = nil } } }
    public internal(set) var outcome: Outcome?
}

/// A passage shown for a moment after going to it.
public struct Spotlight: Equatable, Identifiable, Sendable {
    /// New each time, so that going there twice shows it twice.
    public let id = UUID()
    /// The corners on the board of each line, or of the whole page.
    public let marks: [[Point]]
}

/// A page that words are being picked on, where it is now and with what lies over it.
struct OpenPage {
    let session: PassageSession
    let item: Item
    let place: PagePlacement
    /// Those that are closed.
    let covers: [Rect]

    var words: [PageText.Word] { session.text.words }

    /// The box around a word on the board.
    func bounds(_ word: Int) -> Rect { place.bounds(place.upright(words[word].box)) }

    /// Whether a word can be seen: it is not cropped away, and no closed cover lies over any of it.
    func isShown(_ word: PageText.Word) -> Bool {
        guard place.shows(word.box) else { return false }
        if covers.isEmpty { return true }
        let box = place.bounds(place.upright(word.box))
        return !covers.contains { $0.overlap(with: box) > 0 }
    }

    /// The word nearest to a place on the page.
    func nearest(to p: Point) -> Int? { session.text.nearest(to: p, aspect: place.aspect, where: isShown) }
}

public extension CanvasController {
    /// Half of Apple's 44 point target: how far a finger may be from a word, or from either end of the words picked.
    private static let passageReach = 22.0

    /// The page that words are being picked on, as it is now. `nil` once it is gone or something else is selected.
    internal var openPage: OpenPage? {
        guard let passages, editor.selection.isEmpty, let item = editor.item(passages.page),
            editor.board.isVisible(item),
            case .picture(let picture) = item.content, picture.asset == passages.asset, picture.page == passages.number,
            let place = PagePlacement(item)
        else { return nil }
        return OpenPage(session: passages, item: item, place: place, covers: closedCovers(over: item))
    }

    /// The closed covers in front of an item.
    internal func closedCovers(over item: Item) -> [Rect] {
        editor.board.items(inFrontOf: item.id).filter { $0.isCover && !isOpen($0) }.map(\.bounds)
    }

    var isPickingWords: Bool { openPage != nil }

    /// Whether anything of an item can be seen past the covers that are closed.
    func canPickWords(on item: Item) -> Bool {
        guard case .picture(let picture) = item.content, picture.page != nil else { return false }
        return editor.board.isVisible(item) && hiding(item) != .all
    }

    /// Lets words be picked on a page. False when there are none that can be seen.
    @discardableResult
    func beginPickingWords(on id: UUID, _ text: PageText) -> Bool {
        finishNeatening()
        editingItem = nil
        editor.endTransaction()
        if !isReading { tool = .select }
        editor.selection = []
        guard let item = editor.item(id), case .picture(let picture) = item.content, let place = PagePlacement(item)
        else { return false }
        let session = PassageSession(page: id, asset: picture.asset, number: picture.page, text: text)
        let page = OpenPage(session: session, item: item, place: place, covers: closedCovers(over: item))
        guard text.words.contains(where: page.isShown) else { return false }
        passages = session
        return true
    }

    func endPickingWords() { passages = nil }

    /// The words picked, without any that cannot be seen just now.
    var passage: Passage? {
        guard let page = openPage, let pick = page.session.pick else { return nil }
        return page.session.text.passage(pick.range, where: page.isShown)
    }

    /// The corners on the board of each line of the words picked.
    var passageMarks: [[Point]] {
        guard let place = openPage?.place, let passage else { return [] }
        return passage.lines.compactMap(place.visible).map(place.corners)
    }

    /// Which words are picked, seen or not, and the box around those of each line, on the page: to check that nothing
    /// hidden is given out.
    package var passagePlace: (range: ClosedRange<Int>, lines: [Rect])? {
        guard let passage, let pick = openPage?.session.pick else { return nil }
        return (pick.range, passage.lines)
    }

    /// Where the words picked begin and end on the board, to be taken hold of: above the first and below the last,
    /// where they hide no letters.
    var passageEnds: (start: Point, end: Point)? {
        let marks = passageMarks
        guard let first = marks.first, let last = marks.last else { return nil }
        return (first[0], last[2])
    }

    /// Where the picking has got to, to be kept in sight.
    var passageFocus: Rect? {
        guard let page = openPage, let pick = page.session.pick else { return nil }
        return page.bounds(pick.focus)
    }

    func noteCopied() { passages?.outcome = .copied }

    // MARK: Pointer

    /// Takes hold of the words under the pointer, or of the board beside the page. False when no page is open.
    internal func beginPassage(at view: Point, extending: Bool) -> Bool {
        guard let page = openPage else {
            passages = nil
            return false
        }
        let p = viewport.toBoard(view)
        guard page.item.isHit(at: p, tolerance: 0), let word = page.nearest(to: page.place.toPage(p)) else {
            drag = .pan(last: view)
            return true
        }
        let pick = page.session.pick
        let anchor = pick.map { fixedEnd(of: $0, from: view, word, extending: extending) } ?? word
        let reachesFurther = extending && pick != nil
        if reachesFurther { passages?.pick = .init(anchor: anchor, focus: word) }
        drag = .passage(anchor: anchor, canTap: !reachesFurther)
        return true
    }

    /// The end that stays where it is while the other follows the pointer; `word` when it is to start afresh there.
    private func fixedEnd(of pick: PassageSession.Pick, from view: Point, _ word: Int, extending: Bool) -> Int {
        let range = pick.range
        if let ends = passageEnds {
            let toStart = viewport.toView(ends.start).distance(to: view)
            let toEnd = viewport.toView(ends.end).distance(to: view)
            if min(toStart, toEnd) <= Self.passageReach { return toStart < toEnd ? range.upperBound : range.lowerBound }
        }
        guard extending else { return word }
        return word < range.lowerBound ? range.upperBound : range.lowerBound
    }

    internal func pickWords(from anchor: Int, to p: Point) {
        guard viewport.toView(p).distance(to: downPoint) > Self.tapSlop, let page = openPage,
            let word = page.nearest(to: page.place.toPage(p))
        else { return }
        passages?.pick = .init(anchor: anchor, focus: word)
    }

    /// A tap picks the word under it, opens or closes a cover, or lets go of the words picked. Beside the page, it ends
    /// the picking. False when no words are being picked.
    internal func tapWord(at view: Point) -> Bool {
        guard let page = openPage else { return false }
        let p = viewport.toBoard(view)
        guard page.item.isHit(at: p, tolerance: 0) else {
            passages = nil
            return true
        }
        if let cover = cover(at: p) {
            toggleCover(cover.id)
            return true
        }
        let near = page.nearest(to: page.place.toPage(p))
            .flatMap { page.bounds($0).insetBy(-Self.passageReach / viewport.zoom).contains(p) ? $0 : nil }
        passages?.pick = near.map { .init(anchor: $0, focus: $0) }
        return true
    }

    // MARK: Without a pointer

    private func pickNext(_ word: Int?, extending: Bool) {
        guard let word else { return }
        let anchor = extending ? passages?.pick?.anchor : nil
        passages?.pick = .init(anchor: anchor ?? word, focus: word)
    }

    /// Picks the next word or the one before, or takes one more or one fewer into what is picked.
    func stepPassage(forward: Bool, extending: Bool) {
        guard let page = openPage else { return }
        let words = page.words.indices
        guard let focus = page.session.pick?.focus else {
            pickNext(words.first { page.isShown(page.words[$0]) }, extending: false)
            return
        }
        let next =
            forward
            ? words.dropFirst(focus + 1).first { page.isShown(page.words[$0]) }
            : words.prefix(focus).last { page.isShown(page.words[$0]) }
        pickNext(next, extending: extending)
    }

    /// Goes to the line above or below.
    private func stepPassageLine(down: Bool, extending: Bool) {
        guard let page = openPage, let focus = page.session.pick?.focus else {
            stepPassage(forward: true, extending: false)
            return
        }
        let box = page.words[focus].box
        let start = Point(x: box.midX, y: box.midY + (down ? box.height : -box.height))
        let next = page.session.text.nearest(to: start, aspect: page.place.aspect) { word in
            (down ? word.box.midY > box.maxY : word.box.midY < box.minY) && page.isShown(word)
        }
        pickNext(next, extending: extending)
    }

    /// What a key does while words are being picked. False when it does nothing.
    internal func pickWords(with key: CanvasKey) -> Bool {
        guard case .arrow(let direction, let shift, _) = key else { return false }
        switch direction {
        case .left: stepPassage(forward: false, extending: shift)
        case .right: stepPassage(forward: true, extending: shift)
        case .up: stepPassageLine(down: false, extending: shift)
        case .down: stepPassageLine(down: true, extending: shift)
        }
        return true
    }
}
