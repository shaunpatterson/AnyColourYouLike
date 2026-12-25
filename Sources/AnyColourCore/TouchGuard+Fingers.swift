import Foundation

/// Fingers and hands: which of them rest, which use the tool, and which move the board.
extension TouchGuard {
    private var active: [Contact] { contacts.filter { $0.state != .resting } }

    private func isPalm(_ touch: Touch) -> Bool { touch.kind == .finger && touch.radius >= TouchLimits.palmRadius }

    mutating func landFinger(
        _ touch: Touch, role: TouchRouting.Role, caution: Caution?, typing: Bool
    ) -> [Action] {
        noteTap(touch, isSpoiled: typing || caution != nil || touch.kind == .pointer)
        let others = active
        var contact = Contact(touch, role: role, caution: caution)
        let besidePalm = contacts.contains {
            $0.state == .resting && touch.time - $0.landed <= TouchLimits.together
        }
        if isPalm(touch) || besidePalm { contact.state = .resting }
        contacts.append(contact)
        if contact.state == .resting { return dropInk(of: [contact]) }
        guard others.isEmpty else { return join(contact, others) }
        guard role == .ink else { return [] }
        // PencilKit has taken it already.
        guard caution == nil else { return dropInk(of: [contact]) }
        beginStillness(touch)
        return [.ink]
    }

    /// Another finger beside one or more that count: the two latest to land together are the pair that moves the
    /// board. An earlier one is then a hand.
    private mutating func join(_ contact: Contact, _ others: [Contact]) -> [Action] {
        let time = contact.landed
        let isTooLate = others.contains {
            $0.state == .steering
                || $0.role == .ink && $0.travel > TouchLimits.slop && time - $0.landed > TouchLimits.together
        }
        if isTooLate {
            ignore { $0.id == contact.id }
            return []
        }
        var actions: [Action] = []
        for other in others where other.state == .working {
            if other.role == .tool {
                actions = stop(other, at: time, within: TouchLimits.together, reach: TouchLimits.slop)
            }
        }
        grip = nil
        // A finger that was already doing something starts afresh as one of a pair.
        for i in contacts.indices where contacts[i].state == .working {
            (contacts[i].state, contacts[i].start, contacts[i].travel) = (.waiting, contacts[i].place, 0)
        }
        let hasPartner = others.contains { time - $0.landed <= TouchLimits.together }
        if hasPartner || contact.caution != nil { ignore { time - $0.landed > TouchLimits.together } }
        return actions + dropInk(of: others + [contact])
    }

    mutating func moveFinger(_ touch: Touch) -> [Action] {
        guard let i = contacts.firstIndex(where: { $0.id == touch.id }) else { return [] }
        contacts[i].move(to: touch.place)
        let contact = contacts[i]
        if contact.travel > TouchLimits.slop { tap?.isSpoiled = true }
        guard isPalm(touch), contact.state == .waiting || contact.state == .working else { return [] }
        // A hand touches lightly at first, and often in two places at once.
        tap?.isSpoiled = true
        let hand = active.filter { abs($0.landed - contact.landed) <= TouchLimits.together }
        var actions: [Action] = []
        if contact.state == .working {
            actions = stop(contact, at: touch.time, within: TouchLimits.lead, reach: TouchLimits.drift)
            // Well under way: a thumb pressed flat, not a hand.
            guard actions == [.takeBack] else { return [] }
        }
        ignore { one in hand.contains { $0.id == one.id } }
        return actions + dropInk(of: hand)
    }

    /// Where the two fingers that move something were when they took hold of it.
    var steeringStarts: [Point] { contacts.filter { $0.state == .steering }.map(\.start) }

    /// How far those two have turned since, in radians, clockwise as the board turns things.
    var steeringTurn: Double {
        let pair = contacts.filter { $0.state == .steering }
        guard pair.count == 2 else { return 0 }
        func angle(_ a: Point, _ b: Point) -> Double { atan2(b.y - a.y, b.x - a.x) }
        return (angle(pair[0].place, pair[1].place) - angle(pair[0].start, pair[1].start))
            .remainder(dividingBy: 2 * .pi)
    }

    /// Two fingers move the board, and zoom once they have clearly closed or spread.
    mutating func steer(moved: Set<Int>) -> [Action] {
        let pair = Array(active.prefix(2))
        guard pair.count == 2, !pencilInks, pair.contains(where: { moved.contains($0.id) }) else { return [] }
        let centre = middle(pair[0].place, pair[1].place)
        let gap = pair[0].place.distance(to: pair[1].place)
        var actions: [Action] = []
        if grip == nil {
            let started = Grip(centre: centre, gap: pair[0].start.distance(to: pair[1].start))
            guard mayBegin(pair, hasSpread: abs(gap - started.gap) >= TouchLimits.spread) else { return [] }
            grip = started
            ignore { one in !pair.contains { $0.id == one.id } }
            change({ $0.state == .waiting }, to: .steering)
            actions = dropInk(of: pair) + [.hold]
        }
        guard var held = grip else { return [] }
        if held.zoomingFrom == nil, abs(gap - held.gap) >= TouchLimits.spread { held.zoomingFrom = max(gap, 1) }
        grip = held
        let scale = held.zoomingFrom.map { max(gap, 1) / $0 } ?? 1
        return actions + [.steer(by: centre - held.centre, scale: scale, around: held.centre)]
    }

    /// Beside the Pencil only a pinch counts, and only by both fingers: a hand that slides as it writes may touch in
    /// two places, which keep their distance or move one at a time. Just after the Pencil both must clearly move.
    private func mayBegin(_ pair: [Contact], hasSpread: Bool) -> Bool {
        if pair.contains(where: { $0.caution == .besidePencil }) {
            return hasSpread && pair.allSatisfy { $0.travel > TouchLimits.slop }
        }
        if pair.contains(where: { $0.caution == .settling }) {
            return pair.allSatisfy { $0.travel >= TouchLimits.spread }
        }
        return hasSpread || pair.contains { $0.travel > TouchLimits.slop }
    }

    /// One finger by itself uses the tool, or scrolls.
    mutating func work(at time: Double, moved: Set<Int>) -> [Action] {
        let alone = active
        guard alone.count == 1, let finger = alone.first, let i = contacts.firstIndex(where: { $0.id == finger.id })
        else { return [] }
        if finger.state == .waiting {
            guard mayWork(finger, at: time) else { return [] }
            contacts[i].state = .working
            grip = Grip(centre: finger.place)
            return finger.role == .tool
                ? [.press(finger.start, time: finger.landed), .drag(finger.place, time: time)] : [.hold]
        }
        guard finger.state == .working, moved.contains(finger.id) else { return [] }
        if finger.role == .tool { return [.drag(finger.place, time: time)] }
        return grip.map { [.steer(by: finger.place - $0.centre, scale: 1, around: $0.centre)] } ?? []
    }

    private func mayWork(_ finger: Contact, at time: Double) -> Bool {
        guard finger.caution == nil else { return false }
        let hasMoved = finger.travel > TouchLimits.slop
        return switch finger.role {
        case .tool: hasMoved || time - finger.landed >= TouchLimits.wait
        case .pan: hasMoved
        case .ink, .nothing: false
        }
    }

    mutating func liftFinger(_ touch: Touch) -> [Action] {
        guard let i = contacts.firstIndex(where: { $0.id == touch.id }) else { return [] }
        contacts[i].move(to: touch.place)
        let finger = contacts.remove(at: i)
        let tapped = finishTap(touch, travel: finger.travel)
        switch finger.state {
        case .resting: return tapped
        case .steering:
            // The finger left behind is on its way up too.
            ignore { $0.state == .steering }
            grip = nil
            return tapped
        case .working:
            grip = nil
            if touch.phase == .cancelled {
                return stop(finger, at: touch.time, within: TouchLimits.lead, reach: TouchLimits.drift)
            }
            return (finger.role == .tool ? [.lift(finger.place, time: touch.time)] : []) + doubleTap(touch, by: finger)
        case .waiting:
            guard active.isEmpty else {
                ignore { $0.state == .waiting }
                return tapped
            }
            guard finger.role == .tool, finger.caution == nil, touch.phase == .up else { return tapped }
            return [.press(finger.start, time: finger.landed), .lift(finger.place, time: touch.time)]
                + doubleTap(touch, by: finger)
        }
    }

    private func doubleTap(_ touch: Touch, by finger: Contact) -> [Action] {
        isDoubleTap(touch, by: finger) ? [.doubleTap(finger.place, pencil: false)] : []
    }

    // MARK: Tapping with two or three fingers

    private mutating func noteTap(_ touch: Touch, isSpoiled: Bool) {
        let isWrong = isSpoiled || isPalm(touch) || pencil != nil
        guard !contacts.isEmpty, var together = tap else {
            // A hand already resting there may be part of it.
            tap = Tap(began: touch.time, isSpoiled: isWrong || !contacts.isEmpty)
            return
        }
        together.fingers += 1
        let isLate = touch.time - together.began > TouchLimits.together || contacts.count != together.fingers - 1
        if isWrong || isLate { together.isSpoiled = true }
        tap = together
    }

    private mutating func finishTap(_ touch: Touch, travel: Double) -> [Action] {
        guard var together = tap else { return [] }
        if touch.phase == .cancelled || travel > TouchLimits.slop || touch.time - together.began > TouchLimits.tapTime {
            together.isSpoiled = true
        }
        tap = contacts.isEmpty ? nil : together
        guard contacts.isEmpty, !together.isSpoiled else { return [] }
        return switch together.fingers {
        case 2: [.undo]
        case 3: [.redo]
        default: []
        }
    }

    // MARK: Changing contacts

    private mutating func ignore(_ which: (Contact) -> Bool) { change(which, to: .resting) }

    private mutating func change(_ which: (Contact) -> Bool, to state: Contact.State) {
        for i in contacts.indices where which(contacts[i]) { contacts[i].state = state }
    }

    /// Asking PencilKit to stop would also stop the Pencil, so never while that is writing.
    private func dropInk(of fingers: [Contact]) -> [Action] {
        !pencilInks && fingers.contains { $0.role == .ink } ? [.dropInk] : []
    }

    private func middle(_ a: Point, _ b: Point) -> Point { Point(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
}
