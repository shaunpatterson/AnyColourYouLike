import AnyColourCore
import Foundation

/// The small files that remember where somebody was, which keys they chose and what they were told about copies.
@MainActor
enum PreferencesTarget {
    static func preferences(_ choices: Choices, _: URL) throws {
        switch choices.below(4) {
        case 0: try places(choices)
        case 1: try nudge(choices)
        case 2: try facts(choices)
        default: try keys(choices)
        }
    }

    private static func damaged(_ value: some Encodable, _ choices: Choices) throws -> Data {
        let bytes = try choices.damagedFile(JSONEncoder().encode(value))
        choices.note(bytes.text)
        return bytes
    }

    // MARK: places.json

    private static func places(_ choices: Choices) throws {
        let boards = (0..<3).map { _ in choices.board(atMost: 4) }
        var places = BoardPlaces()
        for board in boards { places.leave(board.id, view(on: board, choices), viewWidth: 800, viewHeight: 600) }
        let bytes = try damaged(places, choices)
        places = KeptFile.read(BoardPlaces.self, from: bytes) ?? BoardPlaces()
        try choices.several(upTo: 6) { _ in
            let board = choices.pick(boards)
            let size = (width: choices.pick([800.0, 320, 1]), height: choices.pick([600.0, 480, 1]))
            if let seen = places.viewport(for: board, viewWidth: size.width, viewHeight: size.height) {
                let corner = seen.toBoard(Point(x: size.width, y: size.height))
                let area = Rect(seen.origin, corner)
                try require(Viewport.zoomRange.contains(seen.zoom), "a board is shown at \(seen.zoom)")
                let shows = board.visibleItems.contains { $0.bounds.intersects(area.insetBy(-1e-3)) }
                try require(shows, "a board is shown where nothing is")
            }
            if choices.once(in: 4) {
                places.forget(board.id)
                let isKnown = places.viewport(for: board, viewWidth: 800, viewHeight: 600) != nil
                try require(!isKnown, "a place that was forgotten is still known")
                return
            }
            try returns(to: board, view(on: board, choices), &places)
        }
        let kept = KeptFile.read(BoardPlaces.self, from: try JSONEncoder().encode(places))
        try require(kept == places, "places are not read again")
    }

    /// Leaving a board and coming back shows the same part of it.
    private static func returns(to board: Board, _ viewport: Viewport, _ places: inout BoardPlaces) throws {
        places.leave(board.id, viewport, viewWidth: 800, viewHeight: 600)
        let area = Rect(viewport.origin, viewport.toBoard(Point(x: 800, y: 600)))
        // Not when something only just touches the edge.
        guard board.visibleItems.contains(where: { $0.bounds.intersects(area.insetBy(1)) }) else { return }
        guard let back = places.viewport(for: board, viewWidth: 800, viewHeight: 600) else {
            throw Broken("the place on a board was not kept")
        }
        let isThere = back.zoom == viewport.zoom && back.origin.distance(to: viewport.origin) < 1e-3
        try require(isThere, "somebody left at \(viewport) and came back at \(back)")
    }

    private static func view(on board: Board, _ choices: Choices) -> Viewport {
        var viewport = Viewport(zoom: choices.pick([1, 0.05, 0.3, 8]))
        let target =
            board.items.isEmpty || choices.once(in: 3) ? choices.point() : choices.pick(board.items).bounds.center
        viewport.origin = target
        viewport.pan(by: Point(x: choices.number(-500...900), y: choices.number(-500...900)))
        // As far as a day of scrolling goes.
        if choices.once(in: 20) { viewport.origin.x = choices.pick([1e9, -1e12, 1e300]) }
        return viewport
    }

    // MARK: copies.json

    private static let dates = [0.0, 60, -60, 1e5, 1e6, 1e7, -1e8, 1e9, 1e12, -1e12, 1e300, -1e300]

    private static func date(_ choices: Choices, near now: Date) -> Date { now.addingTimeInterval(choices.pick(dates)) }

    /// Read as the app does it, which takes numbers of any size.
    private static func nudge(_ choices: Choices) throws {
        var now = Date(timeIntervalSinceReferenceDate: 8e8)
        var nudge = CopyNudge()
        nudge.follow(boards: 2, hasFolder: false, at: now)
        if choices.once(in: 2) { nudge.refuse(at: now) }
        let bytes = try damaged(nudge, choices)
        nudge = (try? JSONDecoder().decode(CopyNudge.self, from: bytes)) ?? CopyNudge()
        var refused = 0
        try choices.several(upTo: 12) { _ in
            now += choices.number(0...40) * 24 * 60 * 60
            let (boards, hasFolder) = (choices.below(5), choices.once(in: 4))
            nudge.follow(boards: boards, hasFolder: hasFolder, at: now)
            if nudge.isDue(boards: boards, at: now) {
                try require(boards > 0 && !hasFolder, "a copy was suggested without a reason")
                nudge.refuse(at: now)
                refused += 1
                try require(!nudge.isDue(boards: 99, at: now), "somebody who refused was asked again at once")
            }
        }
        try require(refused <= 2, "somebody was asked \(refused) times")
        // Whatever the file says, a new library is asked about sometime unless somebody has refused twice.
        do {
            let kept = try JSONDecoder().decode(CopyNudge.self, from: JSONEncoder().encode(nudge))
            try require(kept.isDue(boards: 3, at: now) == nudge.isDue(boards: 3, at: now), "a nudge is not read again")
        } catch let error as Broken { throw error } catch { throw Broken("a nudge cannot be kept: \(error)") }
    }

    /// Dates and names of folders come from settings too.
    private static func facts(_ choices: Choices) throws {
        let now = Date(timeIntervalSinceReferenceDate: 8e8)
        let clock = CopyClock(now: now, calendar: Calendar(identifier: .gregorian), locale: Locale(identifier: "en_US"))
        let boards = (0..<4).map { _ in choices.uuid() }
        func copy() -> CopyFacts.Copy {
            let trouble = choices.pick([
                nil, CopyTrouble.unplugged, .damaged(choices.below(3)), .other(choices.words()),
            ])
            return CopyFacts.Copy(
                folder: choices.words(), place: choices.pick([.device, .drive, .server, .service, .unknown]),
                last: choices.maybe { date(choices, near: now) }, trouble: trouble,
                boards: choices.maybe { Set(boards.prefix(choices.below(5))) }, waiting: choices.below(3))
        }
        var facts = CopyFacts(device: "iPad")
        (facts.boards, facts.isDaily) = (Set(boards.prefix(choices.below(5))), choices.once(in: 2))
        facts.locked = Set(facts.boards.filter { _ in choices.once(in: 2) })
        (facts.lastSaved, facts.backup, facts.sync) = (
            date(choices, near: now), choices.maybe(copy), choices.maybe(copy)
        )
        let line = facts.line(at: clock)
        try require(!line.words.isEmpty, "nothing is said about copies")
        let copies = [facts.backup, facts.sync].compactMap(\.self)
        let isNowhere = copies.allSatisfy { $0.last == nil }
        try require(!isNowhere || line.tone.rawValue >= CopyLine.Tone.onlyHere.rawValue, "said to be copied: \(line)")
        let hasTrouble = copies.contains { $0.trouble != nil }
        try require(!hasTrouble || line.tone == .trouble, "trouble is not told: \(line)")
        for one in copies { _ = facts.leftOut(of: one) }
    }

    // MARK: Keys

    private static let commands: [KeyedCommand] = [
        KeyedCommand(name: "Undo", standard: Keystroke(.character("z"), command: true)),
        KeyedCommand(name: "Group", standard: Keystroke(.character("g"), command: true)),
        // Never in a menu at the same time.
        KeyedCommand(name: "Open", standard: Keystroke(.special(.enter), command: true)),
        KeyedCommand(name: "Go To", standard: Keystroke(.special(.enter), command: true)),
        KeyedCommand(name: "Tidy Up", standard: nil), KeyedCommand(name: "Pen", standard: Keystroke(.character("p"))),
        KeyedCommand(name: "Copy", standard: Keystroke(.character("c"), command: true), isFixed: true),
    ]

    private static func keys(_ choices: Choices) throws {
        var kept = KeyChoices()
        try change(&kept, choices)
        let bytes = choices.below(2) == 0 ? try damaged(kept, choices) : try written(choices)
        kept = (try? JSONDecoder().decode(KeyChoices.self, from: bytes)) ?? KeyChoices()
        try areSound(kept, "as read")
        try choices.several(upTo: 8) { _ in
            try change(&kept, choices)
            try areSound(kept, "after a change")
        }
        let again = try JSONDecoder().decode(KeyChoices.self, from: JSONEncoder().encode(kept))
        try require(again == kept, "keys are not read again")
    }

    /// A file that somebody wrote by hand, with few keys for many commands.
    private static func written(_ choices: Choices) throws -> Data {
        let keys = [keystroke(choices), keystroke(choices), Keystroke(.special(.space)), nil]
        let pairs = commands.map { ($0.name, choices.pick(keys)) }
        let bytes = try JSONEncoder().encode(Dictionary(uniqueKeysWithValues: pairs))
        choices.note(bytes.text)
        return bytes
    }

    private static func change(_ kept: inout KeyChoices, _ choices: Choices) throws {
        let command = choices.pick(commands)
        // The settings offer no way to change those.
        guard !command.isFixed else { return }
        switch choices.below(5) {
        case 0: kept.remove(command)
        case 1: _ = kept.restore(command, among: commands)
        default:
            let keys = (0...choices.below(2)).compactMap { _ in keystroke(choices) }
            let before = kept
            let isRefused = kept.give(keys, to: command, among: commands) != nil
            try require(!isRefused || kept == before, "a key that was refused changed something")
        }
    }

    private static func keystroke(_ choices: Choices) -> Keystroke? {
        let key: Keystroke.Key?
        if choices.below(4) == 0 {
            key = .special(choices.pick(Keystroke.Special.self))
        } else {
            key = Keystroke.character(
                choices.pick(["z", "g", "p", "Z", "ß", "İ", "é", "1", "+", "👍🏽", "ﬁ", " ", "", "up"]))
        }
        return key.map {
            Keystroke(
                $0, command: choices.once(in: 2), shift: choices.once(in: 3), option: choices.once(in: 3),
                control: choices.once(in: 4))
        }
    }

    private static func areSound(_ kept: KeyChoices, _ moment: String) throws {
        for (name, choice) in kept.all {
            if case .key(let key) = choice {
                try require(!key.isReserved, "“\(name)” has a key of the system \(moment)")
            }
        }
        for (i, command) in commands.enumerated() {
            guard let key = kept.key(of: command) else { continue }
            for other in commands[(i + 1)...] where kept.key(of: other) == key {
                let isMeant = command.standard == key && other.standard == key
                try require(isMeant, "“\(command.name)” and “\(other.name)” have the same key \(moment): \(key)")
            }
        }
    }
}
