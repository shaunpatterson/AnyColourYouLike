import Foundation

/// A press on a geometry tool, and how things were when it began.
struct GeometryDrag {
    let part: GeometryTool.Part
    let tool: GeometryTool
    let start: Point
    var sweep: CompassSweep?
}

/// What is pressing on the canvas.
enum Presser {
    case pointer, finger, pencil

    /// How near it must be to something to take hold of it, in view points.
    var slop: Double { self == .pointer ? CanvasController.handleSlop : 22 }
}

/// Set squares, the protractor and the compass.
public extension CanvasController {
    /// This near to an edge, in view points, a finger or pointer that would draw follows the edge.
    private static let edgeSlop = 10.0

    /// The board's units, or points where it has none.
    var measuringScale: BoardScale { editor.board.scale ?? BoardScale(unit: .points) }

    /// Lays a tool in the middle of `view`, in place of any other. The one that is there already goes away.
    func toggleGeometry(_ kind: GeometryTool.Kind, in view: Rect?) {
        guard !isReading else { return }
        cancelScaling()
        if geometry?.kind == kind {
            geometry = nil
            return
        }
        let area = view ?? Rect(x: 0, y: 0, width: 800, height: 600)
        var tool = GeometryTool(
            kind, at: area.center, radius: measuringScale.spacing(least: min(area.width, area.height) / 10) * 2)
        // `place` is a corner, and all of it should be in the middle.
        let shift: Point =
            switch kind {
            case .setSquare45, .setSquare60: Point(x: -tool.corners[1].x / 2, y: -tool.corners[2].y / 2)
            case .protractor: Point(x: 0, y: GeometryTool.protractorRadius / 2)
            case .compass: Point(x: 0, y: 0)
            }
        tool.place = tool.toBoard(shift, zoom: viewport.zoom)
        geometry = tool
    }

    func setGeometryAngle(_ degrees: Double) { if degrees.isFinite { geometry?.arm = degrees } }
    func setGeometryTurn(_ degrees: Double) { if degrees.isFinite { geometry?.turned = degrees } }

    /// `length` is in board units.
    func setCompassRadius(_ length: Double) {
        if length > 0, length <= BoardScale.longest { geometry?.radius = length }
    }

    /// One step more or less of what the tool is for, without dragging.
    func stepGeometry(up: Bool) {
        guard let tool = geometry else { return }
        let way = up ? 1.0 : -1
        switch tool.kind {
        case .setSquare45, .setSquare60: setGeometryTurn(tool.turned.rounded() + way)
        case .protractor: setGeometryAngle(tool.arm.rounded() + way)
        case .compass: setCompassRadius(tool.radius + way * measuringScale.spacing(least: 4 / viewport.zoom))
        }
    }

    /// `shift` is in board units.
    func moveGeometry(by shift: Point) { if let tool = geometry { geometry?.place = tool.place + shift } }

    /// Draws a whole circle with the compass, as one step.
    func drawCircle() {
        guard let tool = geometry, tool.kind == .compass else { return }
        var sweep = CompassSweep(compassInk, from: tool.rotation, pointer: 0)
        sweep.turnAllTheWay()
        if let circle = sweep.stroke(around: tool.place, radius: tool.radius, with: pens) { editor.addStroke(circle) }
    }

    /// How much of the circle is being drawn, in degrees.
    var compassAngle: Double? {
        guard case .geometry(let held) = drag, let sweep = held.sweep else { return nil }
        return sweep.angle * 180 / .pi
    }

    private var compassInk: Stroke { pens.stroke(began: Date.now.timeIntervalSince1970) }

    // MARK: Touching

    /// Whether a finger or pointer at `view` would take hold of a tool, rather than of what is under it.
    /// While a scale is being set, all of the canvas is for that.
    func isOnGeometry(_ view: Point) -> Bool {
        isMarkingScale || geometryPart(at: view, by: .pointer, drawing: false) != nil
    }

    /// What a touch does alone. The Pencil draws even on a tool; only the end of the compass that draws is held by it.
    func role(pencil: Bool, at view: Point, _ settings: TouchSettings) -> TouchRouting.Role {
        let role = routing(settings).role(pencil: pencil, onHandle: isOnHandle(view))
        let part = geometryPart(at: view, by: pencil ? .pencil : .finger, drawing: role == .ink)
        return part == nil ? role : .tool
    }

    internal func geometryPart(at view: Point, by presser: Presser, drawing: Bool) -> GeometryTool.Part? {
        guard let tool = geometry else { return nil }
        let (p, zoom) = (viewport.toBoard(view), viewport.zoom)
        let part = tool.part(at: tool.toOwn(p, zoom: zoom), zoom: zoom, slop: presser.slop)
        if presser == .pencil { return part == .pen ? .pen : nil }
        if part == .body, drawing,
            tool.edges(zoom: zoom).contains(where: { $0.distance(to: p) * zoom <= Self.edgeSlop })
        {
            return nil
        }
        return part
    }

    /// Takes hold of the tool if there is one at `view`.
    internal func beginGeometry(at view: Point, by presser: Presser) -> Bool {
        // A finger that would draw does not get here.
        let isDrawing = presser == .pointer && tool == .pen
        guard let tool = geometry, let part = geometryPart(at: view, by: presser, drawing: isDrawing)
        else { return false }
        let p = viewport.toBoard(view)
        var held = GeometryDrag(part: part, tool: tool, start: p)
        if part == .pen {
            held.sweep = CompassSweep(compassInk, from: tool.rotation, pointer: tool.place.angle(to: p))
        }
        drag = .geometry(held)
        return true
    }

    internal func dragGeometry(_ held: GeometryDrag, to p: Point) {
        guard var tool = geometry, tool.kind == held.tool.kind else { return }
        let pointer = tool.place.angle(to: p)
        let turned = held.tool.rotation + pointer - held.tool.place.angle(to: held.start)
        switch held.part {
        case .body: tool.place = held.tool.place + (p - held.start)
        case .turn: tool.rotation = Self.settled(turned)
        case .arm:
            // Below the baseline it stays at the end it is nearer to.
            let angle = tool.toOwn(p, zoom: 1)
            let degrees = atan2(-angle.y, angle.x) * 180 / .pi
            tool.arm = degrees < -90 ? 180 : degrees.rounded()
        case .opening:
            let step = measuringScale.spacing(least: 2 / viewport.zoom)
            let length = held.tool.radius + tool.place.distance(to: p) - tool.place.distance(to: held.start)
            tool.radius = min(BoardScale.longest, max(step, (length / step).rounded() * step))
            tool.rotation = Self.settled(turned)
        case .pen:
            var held = held
            held.sweep?.turn(to: pointer)
            guard let sweep = held.sweep else { return }
            drag = .geometry(held)
            tool.rotation = sweep.rotation
            liveStroke = sweep.stroke(around: tool.place, radius: tool.radius, with: pens)
        }
        geometry = tool
    }

    internal func finishGeometry(_ held: GeometryDrag) {
        guard held.part == .pen, let arc = liveStroke else { return }
        editor.addStroke(arc)
    }

    /// Whether two fingers that landed at `starts` have the tool between them.
    internal func holdsGeometry(_ starts: [Point]) -> Bool {
        guard starts.count == 2 else { return false }
        let middle = Point(x: (starts[0].x + starts[1].x) / 2, y: (starts[0].y + starts[1].y) / 2)
        return isOnGeometry(middle) || starts.allSatisfy(isOnGeometry)
    }

    /// Moves and turns the tool with two fingers, from where they took hold of it.
    internal func steerGeometry(_ before: GeometryTool, by shift: Point, around centre: Point, turn: Double) {
        guard geometry?.kind == before.kind else { return }
        var tool = before
        tool.rotation = Self.settled(before.rotation + turn)
        tool.place =
            before.place.rotated(by: tool.rotation - before.rotation, around: viewport.toBoard(centre))
            + Point(x: shift.x / viewport.zoom, y: shift.y / viewport.zoom)
        geometry = tool
    }

    // MARK: Drawing

    /// The stroke as it goes along the edge of the tool it was drawn beside, or `nil` if there is none.
    internal func guided(_ stroke: Stroke) -> Stroke? {
        guard let tool = geometry else { return nil }
        let points = stroke.boardPoints
        let zoom = viewport.zoom
        let nearest = tool.edges(zoom: zoom).compactMap { edge in
            edge.strayed(points, zoom: zoom).map { (edge, $0) }
        }
        .min { $0.1 < $1.1 }
        return nearest?.0.straightened(stroke)
    }
}

private extension Point {
    func angle(to p: Self) -> Double { atan2(p.y - y, p.x - x) }
}
