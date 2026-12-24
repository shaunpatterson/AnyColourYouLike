import Foundation

/// A sequence diagram read from a board, with all that somebody has done to it there by hand.
public struct SequenceOnBoard: Sendable {
    /// What was changed on the board and not in the builder.
    public struct ByHand: Equatable, Sendable {
        public var moved = 0
        public var restyled = 0
        /// Parts that were deleted, where the rest of their step is still there.
        public var missing = 0

        public var isEmpty: Bool { self == Self() }

        /// "You have moved 2 parts and restyled 1 by hand."
        public var words: String {
            let parts = [(moved, "moved"), (restyled, "restyled"), (missing, "deleted")].filter { $0.0 > 0 }
                .enumerated().map { i, part in
                    "\(part.1) \(part.0)" + (i > 0 ? "" : part.0 == 1 ? " part" : " parts")
                }
            return parts.isEmpty ? "" : "You have \(parts.formatted(.list(type: .and))) by hand."
        }
    }

    public let frame: UUID
    /// With the words as they are on the board now, and without the steps that were deleted there.
    public private(set) var diagram: SequenceDiagram
    public let theme: SequenceTheme
    public private(set) var byHand = ByHand()

    let source: SequenceSource
    /// Which step of the stored text each step is.
    private(set) var places: [UUID: Int]
    /// What the builder had made, by key.
    let made: [String: SequencePiece]
    /// What is there now.
    let now: [String: Item]
    /// The frame and all that is in it, back to front.
    private let contents: [Item]
    /// Where the corner of the diagram is on the board.
    let corner: Point

    /// `nil` when `frame` holds no diagram. `items` are those that count, among them what is in the frame.
    public init?(_ frame: Item, among items: [Item]) {
        guard let known = frame.sequence else { return nil }
        (self.frame, source, theme) = (frame.id, known, known.look)
        let stored = known.diagram
        diagram = stored
        places = Dictionary(uniqueKeysWithValues: stored.steps.enumerated().map { ($1.id, $0) })
        made = Dictionary(SequenceMaker.pieces(stored, theme).map { ($0.key, $0) }) { first, _ in first }
        var found = [SequencePiece.frameKey: frame]
        for item in items where item.meta.container == frame.id {
            // A copy of a part that was put beside it is somebody's own.
            if let key = item.meta.part?.key, found[key] == nil { found[key] = item }
        }
        now = found
        contents = items.filter { $0.id == frame.id || $0.meta.container == frame.id }
        corner = Self.corner(of: found.values.filter { $0.id != frame.id }, in: frame)
        readBack(frame)
        count()
    }

    /// Where most parts would have the corner. The frame may have been resized, and single parts moved.
    private static func corner(of parts: [Item], in frame: Item) -> Point {
        var votes: [[Int]: (count: Int, corner: Point)] = [:]
        for item in parts {
            guard let place = item.meta.part?.place else { continue }
            let start = Point(x: item.frame.x - place.x, y: item.frame.y - place.y)
            guard start.x.magnitude < 1e12, start.y.magnitude < 1e12 else { continue }
            let key = [Int(start.x.rounded()), Int(start.y.rounded())]
            votes[key, default: (0, start)].count += 1
        }
        let own = Point(x: frame.frame.x, y: frame.frame.y)
        let most = votes.values.map(\.count).max() ?? 0
        // Which of several comes first must not depend on the order of a dictionary.
        return votes.values.filter { $0.count == most }.map(\.corner)
            .min { ($0.distance(to: own), $0.x, $0.y) < ($1.distance(to: own), $1.x, $1.y) } ?? own
    }

    // MARK: What was changed

    /// Takes over what was typed or deleted on the board.
    private mutating func readBack(_ frame: Item) {
        let title = SequenceDiagram.tidied(FrameTitle.tidied(frame.text))
        diagram.title = title == SequenceSource.untitled ? "" : title
        for i in diagram.participants.indices {
            let id = diagram.participants[i].id
            if let name = newWords(SequencePiece.key(person: id, "box")), !name.isEmpty {
                diagram.participants[i].name = name
            }
        }
        var gone: [UUID] = []
        for (i, step) in diagram.steps.enumerated() {
            if isDeleted(step.kind, i) { gone.append(step.id) } else { diagram.steps[i].kind = kind(of: step.kind, i) }
        }
        for id in gone { diagram.remove(id) }
        for person in diagram.participants
        where isGone(SequencePiece.key(person: person.id, "box"))
            && isGone(SequencePiece.key(person: person.id, "life"))
            && diagram.stepCount(of: person.id) == 0
        {
            diagram.removeParticipant(person.id)
        }
    }

    private func isGone(_ key: String) -> Bool { made[key] != nil && now[key] == nil }

    private func isDeleted(_ kind: SequenceDiagram.Step.Kind, _ step: Int) -> Bool {
        func isGone(_ part: String) -> Bool { self.isGone(SequencePiece.key(step: step, part)) }
        return switch kind {
        case .message: isGone("line")
        case .note: isGone("note")
        case .activate: isGone("bar")
        case .open: isGone("block")
        case .branch: isGone("tag") && isGone("rule")
        case .deactivate, .close, .aside: false
        }
    }

    /// What is written there now, if that is not what the builder wrote.
    private func newWords(_ key: String) -> String? {
        guard let old = made[key].map({ Item(content: $0.content).text }), let new = now[key]?.text, old != new
        else { return nil }
        return SequenceDiagram.tidied(new)
    }

    private func kind(of kind: SequenceDiagram.Step.Kind, _ step: Int) -> SequenceDiagram.Step.Kind {
        func words(_ part: String) -> String? { newWords(SequencePiece.key(step: step, part)) }
        switch kind {
        case .message(var message):
            if let new = words("line") {
                message.words = diagram.numbering == nil ? new : String(new.trimmingPrefix(/\d+\. ?/).trimmed)
            }
            if message.bar == .begins, isGone(SequencePiece.key(step: step, "bar")) { message.bar = .unchanged }
            return .message(message)
        case .note(var note):
            note.words = words("note") ?? note.words
            return .note(note)
        case .open(let block, let old):
            return .open(block, words: words("tag").map { Self.untagged($0, block.word) } ?? old)
        case .branch(let old):
            guard let new = words("tag") else { return kind }
            let word = SequenceDiagram.Block.allCases.compactMap(\.branchWord).first { new.hasPrefix($0) }
            return .branch(words: word.map { Self.untagged(new, $0) } ?? (new.isEmpty ? old : new))
        default: return kind
        }
    }

    /// "Repeat: every minute" without what kind of block it is.
    private static func untagged(_ words: String, _ word: String) -> String {
        guard words.hasPrefix(word) else { return words }
        return String(words.dropFirst(word.count).trimmingPrefix(":").trimmed)
    }

    private mutating func count() {
        let left = Set(diagram.steps.compactMap { places[$0.id] })
        let people = Set(diagram.participants.map(\.id))
        for (key, piece) in made {
            guard let item = now[key] else {
                // Not what went with its step.
                if let step = Int(key.prefix { $0 != "." }), !key.hasPrefix("@") {
                    if left.contains(step), !key.hasSuffix(".bar") { byHand.missing += 1 }
                } else if people.contains(where: { key.hasPrefix("@\($0).") }) {
                    byHand.missing += 1
                }
                continue
            }
            if key != SequencePiece.frameKey, SequenceMerge.isMoved(item, piece, corner) { byHand.moved += 1 }
            if SequenceMerge.isRestyled(item.content, from: piece.content) { byHand.restyled += 1 }
        }
    }

    /// What would be on the board after a change, with the corner of the frame at the origin. The frame comes first.
    public func items(of next: SequenceDiagram, _ look: SequenceTheme, tidied: Bool) -> [Item] {
        let editor = Editor(board: Board(title: "", items: contents))
        editor.update(self, to: next, look, tidied: tidied)
        guard let place = editor.item(frame)?.frame else { return [] }
        let items = editor.board.items.map { item in
            var moved = item
            moved.frame = item.frame.offsetBy(Point(x: -place.x, y: -place.y))
            return moved
        }
        return items.filter { $0.id == frame } + items.filter { $0.id != frame }
    }

    /// The step that an item on the board is part of.
    func step(of item: UUID) -> UUID? {
        guard let key = now.first(where: { $0.value.id == item })?.key, !key.hasPrefix("@"),
            let place = Int(key.prefix { $0 != "." })
        else { return nil }
        return places.first { $0.value == place }?.key
    }

    /// Goes on with the identifiers that steps had when the diagram was opened.
    mutating func adoptPlaces(of known: Self) { places = known.places }

    /// The key that a new part had when the diagram was opened.
    func oldKey(of key: String, in next: SequenceDiagram) -> String? {
        guard !key.hasPrefix("@"), let dot = key.firstIndex(of: "."), let step = Int(key[..<dot]) else { return key }
        guard next.steps.indices.contains(step), let old = places[next.steps[step].id] else { return nil }
        return "\(old)\(key[dot...])"
    }
}
