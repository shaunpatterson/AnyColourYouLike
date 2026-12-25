import Foundation

/// What the person has chosen about touch. It belongs to them, not to a board.
public struct TouchSettings: Equatable, Sendable {
    /// The Pencil draws while Select or Pan is chosen.
    public var pencilDraws: Bool
    /// A finger draws while Draw is chosen.
    public var fingerDraws: Bool
    /// One finger scrolls while Draw is chosen and fingers do not draw.
    public var oneFingerScrolls: Bool
    /// Tapping with two fingers undoes, and with three redoes.
    public var tapsUndo: Bool

    public init(pencilDraws: Bool, fingerDraws: Bool, oneFingerScrolls: Bool, tapsUndo: Bool) {
        (self.pencilDraws, self.fingerDraws) = (pencilDraws, fingerDraws)
        (self.oneFingerScrolls, self.tapsUndo) = (oneFingerScrolls, tapsUndo)
    }
}

/// What touches ask of the view, which has PencilKit and the keyboard focus.
public enum TouchRequest: Hashable, Sendable {
    /// Something is about to be drawn.
    case showPens
    /// The canvas is being used, not a field over it.
    case takeFocus
    /// Stop drawing with a finger: it was a hand, or one of several fingers.
    case dropFingerInk
    /// The zoom is changing from moment to moment.
    case pinching
    case pencilUsed
}

/// How things were before a touch did anything.
struct BeforeTouch {
    var viewport: Viewport
    /// The selection, if the touch used the tool. Fingers that only move the board leave it, and typing, alone.
    var selection: Set<UUID>?
    var geometry: GeometryTool?
    var scaling: ScaleMarking?
    /// Whether two fingers have hold of the geometry tool instead of the board.
    var steersGeometry = false
}

public extension CanvasController {
    /// When `wakeTouches` should be called, if a finger is waiting to see what follows it.
    var touchWakeTime: Double? { touches.wakeTime }

    /// Whether the Pencil is drawing just now. PencilKit must not be interrupted.
    var pencilIsInking: Bool { touches.pencilInks }

    /// Whether the stroke that is arriving ended at rest, which asks for a shape.
    func strokeWasHeld(at now: Double) -> Bool { touches.heldStill(at: now) > Self.holdTime }

    func routing(_ settings: TouchSettings) -> TouchRouting {
        TouchRouting(
            tool: tool, pencilDraws: settings.pencilDraws && !isReading, fingerDraws: settings.fingerDraws,
            oneFingerScrolls: settings.oneFingerScrolls,
            editingText: editingItem != nil || isPickingWords || isMarkingScale)
    }

    /// Takes in touches that changed at the same moment. `date` is the time of day, by which strokes are dated:
    /// seconds since 1970.
    func touch(
        _ changed: [TouchGuard.Touch], settings: TouchSettings, date: Double = Date.now.timeIntervalSince1970
    ) -> Set<TouchRequest> {
        onTouch()
        var requests: Set<TouchRequest> = []
        for touch in changed where touch.phase == .down {
            var chosen = settings
            // A mouse cannot scroll with two fingers, and rests no hand on the screen.
            if touch.kind == .pointer { chosen.oneFingerScrolls = true }
            let role = role(pencil: touch.kind == .pencil, at: touch.place, chosen)
            // PencilKit has taken a finger that moves a geometry tool for one that draws.
            if tool == .pen, touch.kind != .pencil, role == .tool { requests.insert(.dropFingerInk) }
            if touch.kind == .pencil { requests.insert(.pencilUsed) }
            requests.formUnion(perform(touches.land(touch, role: role, typing: editingItem != nil), settings, date))
        }
        requests.formUnion(perform(touches.move(changed.filter { $0.phase == .moved }), settings, date))
        for touch in changed where touch.phase == .up || touch.phase == .cancelled {
            requests.formUnion(perform(touches.lift(touch), settings, date))
        }
        return requests
    }

    /// Lets a finger that has held still for long enough do its work.
    func wakeTouches(at time: Double) -> Set<TouchRequest> {
        guard let wake = touches.wakeTime, wake <= time else { return [] }
        // The tool is all that waits, whatever the settings.
        return Set(touches.wake(at: time).compactMap(use))
    }

    private func perform(_ actions: [TouchGuard.Action], _ settings: TouchSettings, _ date: Double) -> Set<TouchRequest>
    {
        var requests: Set<TouchRequest> = []
        for action in actions {
            switch action {
            case .undo, .redo, .doubleTap: finish(action, settings, date)
            case .ink: requests.insert(.showPens)
            case .dropInk: requests.insert(.dropFingerInk)
            case .hold:
                beforeTouch = BeforeTouch(
                    viewport: viewport, geometry: geometry, scaling: scaling,
                    steersGeometry: holdsGeometry(touches.steeringStarts))
            case .steer(let shift, let scale, let centre):
                if steer(by: shift, scale: scale, around: centre) { requests.insert(.pinching) }
            case .takeBack: takeBackTouch()
            case .press, .drag, .lift, .cancel: if let request = use(action) { requests.insert(request) }
            }
        }
        return requests
    }

    /// Taps that mean something of their own.
    private func finish(_ tap: TouchGuard.Action, _ settings: TouchSettings, _ date: Double) {
        if case .doubleTap(let place, let pencil) = tap {
            doubleTap(at: place, pencil: pencil && settings.pencilDraws, date: date)
        } else if settings.tapsUndo {
            undoByTap(redoing: tap == .redo)
        }
    }

    /// Passes a touch on to the selected tool.
    private func use(_ action: TouchGuard.Action) -> TouchRequest? {
        switch action {
        case .press(let place, let time):
            beforeTouch = BeforeTouch(
                viewport: viewport, selection: editor.selection, geometry: geometry, scaling: scaling)
            press(at: place, time: time, extending: false, by: touches.pencil == nil ? .finger : .pencil)
            // With Draw chosen it can only have been a geometry tool, and the pens stay.
            return tool == .pen ? .showPens : .takeFocus
        case .drag(let place, let time): pointerMoved(to: place, time: time)
        case .lift(let place, let time): pointerUp(at: place, time: time)
        case .cancel(let place, let time):
            cancelTouch()
            pointerUp(at: place, time: time)
        default: break
        }
        return nil
    }

    /// Always from where the board was taken hold of, so that nothing adds up, or is lost where the zoom ends.
    /// Returns whether the board is being zoomed.
    private func steer(by shift: Point, scale: Double, around centre: Point) -> Bool {
        guard let before = beforeTouch else { return false }
        if before.steersGeometry, let held = before.geometry {
            steerGeometry(held, by: shift, around: centre, turn: touches.steeringTurn)
            return false
        }
        var next = before.viewport
        next.zoom(by: scale, at: centre)
        next.pan(by: shift)
        if next != viewport { viewport = next }
        return scale != 1
    }

    /// Puts back what a hand did before the Pencil landed.
    private func takeBackTouch() {
        guard let before = beforeTouch else { return }
        beforeTouch = nil
        if viewport != before.viewport { viewport = before.viewport }
        // Not if it has been put away or changed for another meanwhile.
        if let was = before.geometry, geometry?.kind == was.kind { geometry = was }
        if let was = before.scaling, scaling?.item == was.item { scaling = was }
        guard let selection = before.selection else { return }
        editor.rollBack()
        letGo()
        guard editor.selection != selection else { return }
        editor.selection = selection
        editor.forgetMissing()
    }

    private func doubleTap(at place: Point, pencil: Bool, date: Double) {
        guard tool == .select, !isOnGeometry(place) else { return }
        if pencil {
            pencilDoubleTap(at: place, time: date)
        } else {
            doubleClick(at: place)
        }
    }

    private func undoByTap(redoing: Bool) {
        guard !isDragging else { return }
        finishNeatening()
        let before = editor.board
        if redoing { editor.redo() } else { editor.undo() }
        undoNote = UndoNote(from: before, to: editor.board, redoing: redoing)
    }
}
