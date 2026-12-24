import Foundation

/// Changing a diagram step by step. Whatever is done, every block that begins also ends.
public extension SequenceDiagram {
    // MARK: Participants

    /// Adds those whose names are given, separated by commas or on lines of their own, but for those already there.
    @discardableResult
    mutating func addParticipants(_ names: String) -> [String] {
        var added: [String] = []
        for part in names.split(whereSeparator: { $0 == "," || $0.isNewline }) {
            let name = Self.tidied(String(part.trimmed.prefix(200)))
            guard !name.isEmpty, participants.count < Self.participantLimit,
                !participants.contains(where: { $0.title.caseInsensitiveCompare(name) == .orderedSame })
            else { continue }
            let id = freeID(for: name)
            participants.append(Participant(id: id, name: name, isActor: Self.isPerson(name)))
            added.append(id)
        }
        return added
    }

    /// Whether a name is that of a role people have.
    private static func isPerson(_ name: String) -> Bool {
        ["user", "customer", "client", "person", "admin", "me", "teacher", "student", "patient", "guest", "visitor"]
            .contains(name.lowercased())
    }

    /// How many steps go with a participant.
    func stepCount(of id: String) -> Int { steps.count { $0.kind.people.contains(id) } }

    /// Takes a participant away, with the messages and notes that need it.
    mutating func removeParticipant(_ id: String) {
        participants.removeAll { $0.id == id }
        steps.removeAll { $0.kind.people.contains(id) }
    }

    mutating func moveParticipant(_ id: String, by step: Int) {
        guard let from = participants.firstIndex(where: { $0.id == id }),
            participants.indices.contains(from + step)
        else { return }
        participants.insert(participants.remove(at: from), at: from + step)
    }

    // MARK: Steps

    func place(of id: UUID) -> Int? { steps.firstIndex { $0.id == id } }

    /// How many blocks each step is in. What opens, divides and closes a block is not in it.
    var depths: [Int] {
        var depth = 0
        return steps.map { step in
            switch step.kind {
            case .open:
                depth += 1
                return depth - 1
            case .branch: return max(0, depth - 1)
            case .close:
                depth = max(0, depth - 1)
                return depth
            default: return depth
            }
        }
    }

    /// The block around the place before step `i`, by the step that opens it.
    func opener(around i: Int) -> Int? {
        var closed = 0
        for place in steps[..<min(i, steps.count)].indices.reversed() {
            if case .close = steps[place].kind { closed += 1 }
            guard case .open = steps[place].kind else { continue }
            if closed == 0 { return place }
            closed -= 1
        }
        return nil
    }

    /// Where the block that step `i` opens is closed.
    func closer(of i: Int) -> Int? {
        var depth = 0
        for place in steps[i...].indices {
            if case .open = steps[place].kind { depth += 1 }
            if case .close = steps[place].kind { depth -= 1 }
            if depth == 0 { return place }
        }
        return nil
    }

    /// Whether every block closes, and every part is in a block that has several.
    var isSound: Bool {
        var open: [Block] = []
        for step in steps {
            switch step.kind {
            case .open(let block, _): open.append(block)
            case .branch: if open.last?.branch == nil { return false }
            case .close: if open.popLast() == nil { return false }
            default: break
            }
        }
        return open.isEmpty
    }

    /// Puts a step before the one now at `target`, or last. A block goes with all that is in it. Returns whether it
    /// could: the end of a block cannot go before its beginning, for example.
    @discardableResult
    mutating func move(_ id: UUID, to target: Int) -> Bool {
        guard let from = place(of: id), (0...steps.count).contains(target) else { return false }
        var last = from
        if case .open = steps[from].kind { last = closer(of: from) ?? from }
        guard target < from || target > last + 1 else { return false }
        var next = self
        let moving = next.steps[from...last]
        next.steps.removeSubrange(from...last)
        next.steps.insert(contentsOf: moving, at: target < from ? target : target - moving.count)
        guard next.isSound else { return false }
        self = next
        return true
    }

    /// Moves a step past its neighbor.
    @discardableResult
    mutating func move(_ id: UUID, earlier: Bool) -> Bool {
        guard let from = place(of: id) else { return false }
        if earlier { return move(id, to: from - 1) }
        var last = from
        if case .open = steps[from].kind { last = closer(of: from) ?? from }
        return move(id, to: last + 2)
    }

    /// Takes a step away. Of a block only its frame goes, and what is in it stays.
    mutating func remove(_ id: UUID) {
        guard let place = place(of: id) else { return }
        guard case .open = steps[place].kind, let end = closer(of: place) else {
            if case .close = steps[place].kind { return }
            steps.remove(at: place)
            return
        }
        let around = depths
        for i in (place...end).reversed() {
            if case .branch = steps[i].kind, around[i] == around[place] { steps.remove(at: i) }
            if i == place || i == end { steps.remove(at: i) }
        }
    }

    /// Adds steps before the one at `target`, unless there would be too many.
    mutating func insert(_ added: [Step], at target: Int) {
        guard steps.count + added.count <= Self.stepLimit else { return }
        steps.insert(contentsOf: added, at: min(max(0, target), steps.count))
    }

    /// Puts a block around a step, or around the block that it opens. Returns what opens the new one.
    @discardableResult
    mutating func wrap(_ id: UUID, in block: Block) -> UUID? {
        guard let place = place(of: id), steps.count + 2 <= Self.stepLimit else { return nil }
        var last = place
        switch steps[place].kind {
        case .open: last = closer(of: place) ?? place
        case .branch, .close: return nil
        default: break
        }
        let opener = Step(.open(block, words: ""))
        steps.insert(Step(.close), at: last + 1)
        steps.insert(opener, at: place)
        return opener.id
    }

    // MARK: Which is which

    /// Gives steps that were read from a text the identifiers of those in `old` that they stand for: the same ones,
    /// wherever they are now, and otherwise the changed ones between the same neighbors.
    mutating func adoptSteps(of old: Self) {
        var places: [Int?] = Array(repeating: nil, count: steps.count)
        var isTaken = Array(repeating: false, count: old.steps.count)
        // The longest common beginning and end do most of the work, as only one line is typed in at a time.
        let start = zip(steps, old.steps).prefix { $0 == $1 }.count
        let room = min(steps.count, old.steps.count) - start
        let end = zip(steps.reversed(), old.steps.reversed()).prefix(room).prefix { $0 == $1 }.count
        for i in 0..<start { (places[i], isTaken[i]) = (i, true) }
        for i in 0..<end {
            let place = old.steps.count - 1 - i
            (places[steps.count - 1 - i], isTaken[place]) = (place, true)
        }
        let changed = start..<(steps.count - end)
        let before = start..<(old.steps.count - end)
        for i in changed {
            if let same = before.first(where: { !isTaken[$0] && old.steps[$0] == steps[i] }) {
                (places[i], isTaken[same]) = (same, true)
            }
        }
        for i in changed where places[i] == nil {
            if let alike = before.first(where: { !isTaken[$0] && old.steps[$0].kind.isAlike(steps[i].kind) }) {
                (places[i], isTaken[alike]) = (alike, true)
            }
        }
        for (i, place) in places.enumerated() { if let place { steps[i].id = old.steps[place].id } }
    }
}

private extension SequenceDiagram.Step.Kind {
    /// Whether one could be the other after a change.
    func isAlike(_ other: Self) -> Bool {
        switch (self, other) {
        case (.message, .message), (.note, .note), (.open, .open), (.branch, .branch), (.close, .close),
            (.activate, .activate), (.deactivate, .deactivate):
            true
        default: false
        }
    }
}
