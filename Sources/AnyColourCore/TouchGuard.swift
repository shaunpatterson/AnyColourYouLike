import Foundation

/// The numbers that tell a resting hand from fingers that mean something. Every one is a guess: none has been
/// tried with a real hand on a real iPad. They are all here so that they can be tuned together.
enum TouchLimits {
    /// Points. A contact this wide is a hand; a fingertip reports roughly 10 to 25, and a flat thumb more.
    static let palmRadius = 45.0
    /// Seconds after the Pencil lifts during which new fingers are taken for the writing hand.
    static let settling = 0.5
    /// Seconds a finger waits, holding still, before it does anything: a second finger or the Pencil may follow.
    static let wait = 0.1
    /// Seconds within which fingers land that belong together.
    static let together = 0.2
    /// What a touch did is undone if it landed at most this many seconds before the Pencil…
    static let lead = 0.6
    /// …or has moved at most this many points since: a hand resting while its owner thinks.
    static let drift = 40.0
    /// Points a finger may move and still be tapping.
    static let slop = 10.0
    /// Points by which two fingers must close or spread to zoom, or, beside the Pencil, to do anything.
    static let spread = 24.0
    /// Seconds from the first finger landing to the last one lifting in a tap that undoes or redoes.
    static let tapTime = 0.3
    /// Points a tip at rest still jitters by.
    static let jitter = 4.0
}

/// Sees every touch on the canvas and decides which of them count, so that a hand can rest on the screen
/// while it writes. It only decides: `CanvasController` carries out the actions.
public struct TouchGuard: Sendable {
    public enum Kind: Sendable { case pencil, finger, pointer }
    public enum Phase: Sendable { case down, moved, up, cancelled }

    /// One touch at one moment. Places are in view points and times in seconds, from any one clock.
    public struct Touch: Equatable, Sendable {
        public var id: Int
        public var kind: Kind
        public var phase: Phase
        public var place: Point
        public var time: Double
        /// Half the width of the contact.
        public var radius: Double
        /// How many quick taps in the same place this makes, as the system counts them.
        public var taps: Int

        public init(id: Int, kind: Kind, phase: Phase, place: Point, time: Double, radius: Double, taps: Int = 1) {
            (self.id, self.kind, self.phase, self.place) = (id, kind, phase, place)
            (self.time, self.radius, self.taps) = (time, radius, taps)
        }
    }

    enum Action: Equatable, Sendable {
        /// The selected tool goes down, moves, lifts, or stops where it is because something else began.
        case press(Point, time: Double)
        case drag(Point, time: Double)
        case lift(Point, time: Double)
        case cancel(Point, time: Double)
        /// Fingers take hold of the board, and then have moved it so far from where it was when they did.
        case hold
        case steer(by: Point, scale: Double, around: Point)
        /// Puts back all that was done since the last press or hold.
        case takeBack
        /// PencilKit is drawing with the Pencil, or with a finger.
        case ink
        /// PencilKit may be drawing with a finger that turned out not to be writing.
        case dropInk
        case doubleTap(Point, pencil: Bool)
        case undo, redo
    }

    /// Why a finger is not trusted: it landed beside the Pencil, or just after it.
    enum Caution { case settling, besidePencil }

    struct Contact {
        /// Resting contacts do nothing until they lift.
        enum State { case waiting, working, steering, resting }

        let id: Int
        let role: TouchRouting.Role
        let caution: Caution?
        var start: Point
        let landed: Double
        var place: Point
        /// The furthest it has been from where it landed.
        var travel = 0.0
        var state = State.waiting

        init(_ touch: Touch, role: TouchRouting.Role, caution: Caution?) {
            (id, self.role, self.caution) = (touch.id, role, caution)
            (start, place, landed) = (touch.place, touch.place, touch.time)
        }

        mutating func move(to next: Point) {
            place = next
            travel = max(travel, start.distance(to: next))
        }
    }

    /// Where the board was taken hold of, and how far apart the fingers were when they began to zoom.
    struct Grip {
        var centre: Point
        var gap = 0.0
        var zoomingFrom: Double?
    }

    /// Fingers that may turn out to have tapped together.
    struct Tap {
        let began: Double
        var fingers = 1
        var isSpoiled: Bool
    }

    /// When the tip that draws last came to rest.
    struct Stillness {
        let id: Int
        var place: Point
        var since: Double
        var ended: Double?
    }

    /// Fingers and hands on the screen, in the order they landed.
    var contacts: [Contact] = []
    var grip: Grip?
    var tap: Tap?
    private(set) var pencil: Contact?
    private var pencilLifted = -Double.infinity
    private var stillness: Stillness?

    /// Whether the Pencil is making a mark. The board must not move under it.
    var pencilInks: Bool { pencil?.role == .ink }

    /// When a finger holding still should be looked at again, if one is waiting to use a tool.
    var wakeTime: Double? {
        let waiting = contacts.filter { $0.state != .resting }
        guard waiting.count == 1, waiting[0].state == .waiting, waiting[0].role == .tool, waiting[0].caution == nil
        else { return nil }
        return waiting[0].landed + TouchLimits.wait
    }

    /// How long the tip that draws has been still. Asked when a stroke arrives, which may be before or after
    /// its touch has lifted.
    func heldStill(at now: Double) -> Double { stillness.map { ($0.ended ?? now) - $0.since } ?? 0 }

    // MARK: Taking in touches

    /// `role` is what the touch would do alone. Text being typed is never undone by a tap.
    mutating func land(_ touch: Touch, role: TouchRouting.Role, typing: Bool) -> [Action] {
        if touch.kind == .pencil { return landPencil(touch, role: role) }
        var caution: Caution?
        if touch.kind == .finger {
            if pencil != nil {
                caution = .besidePencil
            } else if touch.time - pencilLifted < TouchLimits.settling {
                caution = .settling
            }
        }
        return landFinger(touch, role: role, caution: caution, typing: typing)
    }

    mutating func move(_ touches: [Touch]) -> [Action] {
        guard let time = touches.last?.time else { return [] }
        var actions: [Action] = []
        for touch in touches {
            if touch.id == stillness?.id { follow(touch) }
            if touch.id == pencil?.id {
                pencil?.move(to: touch.place)
                if pencil?.role == .tool { actions.append(.drag(touch.place, time: touch.time)) }
            } else {
                actions += moveFinger(touch)
            }
        }
        let moved = Set(touches.map(\.id))
        return actions + steer(moved: moved) + work(at: time, moved: moved)
    }

    /// A finger has held still for long enough.
    mutating func wake(at time: Double) -> [Action] { work(at: time, moved: []) }

    mutating func lift(_ touch: Touch) -> [Action] {
        if touch.id == stillness?.id {
            follow(touch)
            stillness?.ended = touch.time
        }
        guard touch.id == pencil?.id, var tip = pencil else { return liftFinger(touch) }
        tip.move(to: touch.place)
        (pencil, pencilLifted) = (nil, touch.time)
        var actions: [Action] = []
        if tip.role == .tool {
            actions = [touch.phase == .up ? .lift(tip.place, time: touch.time) : .cancel(tip.place, time: touch.time)]
        }
        if isDoubleTap(touch, by: tip) { actions.append(.doubleTap(tip.place, pencil: true)) }
        return actions
    }

    /// The Pencil always counts, whatever else is on the screen. It came with the hand that is resting there.
    private mutating func landPencil(_ touch: Touch, role: TouchRouting.Role) -> [Action] {
        var actions: [Action] = []
        if let hand = contacts.first(where: { $0.state == .working || $0.state == .steering }) {
            actions = stop(hand, at: touch.time, within: TouchLimits.lead, reach: TouchLimits.drift)
        }
        for i in contacts.indices { contacts[i].state = .resting }
        grip = nil
        tap?.isSpoiled = true
        pencil = Contact(touch, role: role, caution: nil)
        guard role == .ink else { return actions + [.press(touch.place, time: touch.time)] }
        beginStillness(touch)
        return actions + [.ink]
    }

    mutating func beginStillness(_ touch: Touch) {
        stillness = Stillness(id: touch.id, place: touch.place, since: touch.time)
    }

    private mutating func follow(_ touch: Touch) {
        guard var next = stillness, next.place.distance(to: touch.place) > TouchLimits.jitter else { return }
        (next.place, next.since) = (touch.place, touch.time)
        stillness = next
    }

    /// Puts back what a touch did if it landed lately or has hardly moved; otherwise leaves things as they are.
    func stop(_ contact: Contact, at time: Double, within window: Double, reach: Double) -> [Action] {
        if time - contact.landed <= window || contact.travel <= reach { return [.takeBack] }
        return contact.state == .working && contact.role == .tool ? [.cancel(contact.place, time: time)] : []
    }

    func isDoubleTap(_ touch: Touch, by contact: Contact) -> Bool {
        touch.phase == .up && touch.taps == 2 && contact.travel <= TouchLimits.slop
    }
}
