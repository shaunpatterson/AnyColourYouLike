import Foundation
import Observation

/// Turns pointer input into edits. Platform views only forward events here.
@Observable
public final class CanvasController {
    enum Drag {
        case pan(last: Point)
        case move(start: Point, frame: Rect)
        case resize(anchor: Point, frame: Rect)
        case marquee(start: Point)
        case create(start: Point)
        case connect(start: Point, item: UUID?, arrow: Bool)
        case draw([StrokePoint], began: Double)
        case erase
        case rotate(pivot: Point, last: Double)
        case end(connector: UUID, isStart: Bool)
    }

    /// Sizes in view points; divided by zoom to get board units.
    static let hitSlop = 6.0
    static let handleSlop = 14.0
    static let gridSpacing = 20.0
    static let tapSlop = 4.0
    /// Seconds the pointer must rest at the end of a stroke to ask for a shape.
    public static let holdTime = 0.5

    public let editor: Editor
    public var tool = Tool.select {
        didSet {
            if tool != .select { editor.selection = [] }
        }
    }
    public var viewport = Viewport()
    public var inkColor = RGBA.black
    public var inkWidth = 4.0
    public var inkType = "com.apple.ink.pen"
    public var snapsToGrid = false
    public var snapsToItems = true
    /// Recognise a roughly drawn line, rectangle or ellipse when the pointer is held still.
    public var snapsToShapes = true
    /// Board rectangle of the selection box being dragged.
    public internal(set) var marquee: Rect?
    /// The stroke being drawn, before it is committed.
    public private(set) var liveStroke: Stroke?
    /// Board coordinates of alignment guides to show during a move.
    public internal(set) var guides: (x: Double?, y: Double?) = (nil, nil)
    /// Set when a new or double-clicked item should open for text entry.
    public var editingItem: UUID?
    var drag: Drag?
    var downPoint = Point.zero
    var lastMoveTime = 0.0

    public init(editor: Editor) {
        self.editor = editor
    }

    // MARK: Pointer

    public func pointerDown(at view: Point, time: Double, extending: Bool = false) {
        let p = viewport.toBoard(view)
        downPoint = view
        lastMoveTime = time
        editingItem = nil
        switch tool {
        case .hand: drag = .pan(last: view)
        case .select: beginSelection(at: p, extending: extending)
        case .pen:
            drag = .draw([point(p, at: 0)], began: time)
        case .eraser: beginErasing(at: p)
        case .shape, .sticky, .text, .connector: beginCreating(at: p)
        }
    }

    public func pointerMoved(to view: Point, time: Double) {
        let p = viewport.toBoard(view)
        if view.distance(to: downPoint) > Self.tapSlop { lastMoveTime = time }
        switch drag {
        case .pan(let last):
            viewport.pan(by: view - last)
            drag = .pan(last: view)
        case .move(let start, let frame):
            move(from: start, to: p, original: frame)
        case .resize(let anchor, _):
            let q = snapped(p)
            editor.resize(to: Rect(anchor, q))
        case .marquee(let start):
            marquee = Rect(start, p)
            editor.select(in: Rect(start, p))
        case .draw(let points, let began): extend(points, began: began, to: view, time: time)
        case .erase: editor.erase(at: p, radius: Self.hitSlop / viewport.zoom)
        case .create, .rotate, .end: adjust(to: p)
        case .connect(let start, _, let arrow):
            liveStroke = nil
            marquee = nil
            connectorPreview = Connector(start: .init(point: start), end: .init(point: p, arrow: arrow))
        case nil: break
        }
    }

    private func extend(_ points: [StrokePoint], began: Double, to view: Point, time: Double) {
        let p = viewport.toBoard(view)
        if let last = points.last, Point(x: last.x, y: last.y).distance(to: p) < 0.5 / viewport.zoom { return }
        let longer = points + [point(p, at: time - began)]
        drag = .draw(longer, began: began)
        liveStroke = stroke(longer, began: began)
        downPoint = view
        lastMoveTime = time
    }

    /// The line being dragged out by the connector tool.
    public private(set) var connectorPreview: Connector?

    public func pointerUp(at view: Point, time: Double) {
        let p = viewport.toBoard(view)
        defer {
            drag = nil
            marquee = nil
            liveStroke = nil
            connectorPreview = nil
            guides = (nil, nil)
            editor.endTransaction()
        }
        switch drag {
        case .create(let start): create(from: start, to: snapped(p))
        case .connect(let start, let item, let arrow): connect(start, item: item, to: p, arrow: arrow)
        case .draw(var points, let began):
            if points.count == 1 { points.append(point(p, at: time - began)) }
            commit(stroke(points, began: began), heldStill: time - lastMoveTime > Self.holdTime)
        case .pan, .move, .resize, .marquee, .erase, .rotate, .end, nil: break
        }
    }

    public func doubleClick(at view: Point) {
        guard let item = editor.hit(viewport.toBoard(view), tolerance: Self.hitSlop / viewport.zoom), !item.locked
        else {
            create(.text(TextBox(frame: textFrame(at: viewport.toBoard(view)))), edit: true)
            return
        }
        switch item.content {
        case .shape, .sticky, .text, .table, .link, .file, .board:
            editor.select(item.id)
            editingItem = item.id
        case .ink, .picture, .connector: editor.select(item.id)
        }
    }

    private func beginCreating(at p: Point) {
        if case .connector(let arrow) = tool {
            drag = .connect(start: p, item: attachable(at: p), arrow: arrow)
        } else {
            drag = .create(start: snapped(p))
        }
    }

    private func beginErasing(at p: Point) {
        editor.beginTransaction()
        editor.erase(at: p, radius: Self.hitSlop / viewport.zoom)
        drag = .erase
    }

    // MARK: Ink

    private func point(_ p: Point, at offset: Double) -> StrokePoint {
        StrokePoint(
            x: p.x, y: p.y, timeOffset: offset, width: inkWidth, height: inkWidth, opacity: 1, force: 1,
            azimuth: 0, altitude: .pi / 2, secondaryScale: 1, threshold: 0)
    }

    private func stroke(_ points: [StrokePoint], began: Double) -> Stroke {
        Stroke(
            inkType: inkType, color: inkColor, createdAt: began, randomSeed: UInt32.random(in: .min ... .max),
            points: points)
    }

    /// Adds a finished stroke, turning it into a shape if it was held and looks like one.
    public func commit(_ stroke: Stroke, heldStill: Bool) {
        if snapsToShapes, heldStill, let content = ShapeRecognizer.recognize(stroke) {
            editor.insert(content, select: false)
        } else {
            editor.addStroke(stroke)
        }
    }
}
