import Foundation
import Observation

/// Turns pointer input into edits. Platform views only forward events here.
@Observable
public final class CanvasController {
    enum Drag {
        case pan(last: Point)
        case move(start: Point, frame: Rect)
        case resize(Handle, frame: Rect, angle: Double)
        case marquee(start: Point)
        case create(start: Point)
        case connect(start: Point, item: UUID?, arrow: Bool)
        case draw(Stroke)
        case erase
        case lasso([Point])
        case laser
        case rotate(pivot: Point, last: Double)
        case end(connector: UUID, isStart: Bool)
        /// A press on the box of a checklist line, which ticks it unless the pointer then moves.
        case tick(CheckBox, start: Point)
        /// A press on a cover, which opens or closes it unless the pointer then moves.
        case cover(UUID, start: Point)
        /// Picks words of a PDF page, from this one on. A tap picks one, unless it was to reach further.
        case passage(anchor: Int, canTap: Bool)
    }

    /// Sizes in view points; divided by zoom to get board units.
    static let hitSlop = 6.0
    static let handleSlop = 14.0
    static let tapSlop = 4.0
    /// Seconds the pointer must rest at the end of a stroke to ask for a shape.
    public static let holdTime = 0.5

    public let editor: Editor
    public var tool = Tool.select {
        didSet {
            if isReading, tool != .hand, tool != .laser {
                tool = .hand
                return
            }
            finishNeatening()
            if tool != .select { editor.selection = [] }
            (writing, lastTap, passages) = (nil, nil, nil)
            connectedItemOffer = nil
        }
    }
    public var viewport = Viewport()
    /// The pens and how they are set; `inkType` and its neighbours speak of the one in hand.
    public var pens = PenSet()
    public var snapsToGrid = false
    public var snapsToItems = true
    /// Recognise a roughly drawn line, arrow or shape when the pointer is held still.
    public var snapsToShapes = true
    /// Erase what a quick zigzag is scribbled over, instead of keeping the zigzag.
    public var scratchesToErase = true
    /// Held while dragging (Shift): one axis, fixed aspect, 45 degree lines.
    public var constrains = false
    /// The board is only looked at: fingers and the Pencil scroll, and a tap opens a card.
    public var isReading = false {
        didSet {
            guard isReading != oldValue else { return }
            // What was being typed is kept.
            editingItem = nil
            editor.endTransaction()
            editor.selection = []
            tool = isReading ? .hand : .select
            editor.isReadOnly = isReading
        }
    }
    /// The looks given to newly created items.
    public var styles = InsertStyles()
    /// The loop being drawn with the lasso, in board coordinates.
    public internal(set) var lassoPath: [Point] = []
    /// Recent positions of the laser pointer, in board coordinates.
    public internal(set) var laserTrail: [Point] = []
    /// Board rectangle of the selection box being dragged.
    public internal(set) var marquee: Rect?
    /// Covers that are open here, so that what is under them shows.
    public internal(set) var openCovers: Set<UUID> = []
    /// The stroke being drawn, before it is committed.
    public private(set) var liveStroke: Stroke?
    /// Handwriting shown neater than it is on the board, while its strength is being chosen.
    public internal(set) var neatening: NeatPreview?
    /// Board coordinates of alignment guides to show during a move.
    public internal(set) var guides: (x: Double?, y: Double?) = (nil, nil)
    /// Set when a new or double-clicked item should open for text entry.
    public var editingItem: UUID? { didSet { if editingItem != oldValue { changeTyping(from: oldValue) } } }
    /// The words being typed, while `editingItem` is something they can be formatted in.
    public internal(set) var typing: TextSession?
    /// Set when somebody wants to choose when checklist lines are due, for the app to ask.
    public var dueRequest: DueRequest?
    /// Set when somebody wants to make or change a graph, for the app to ask what of.
    public var graphRequest: GraphRequest?
    /// Words for the plain field being typed in, which only that field knows where to put.
    public var wordsForField: String?
    /// Finds the checklist line whose box is within reach of a point of the board. Only drawing knows where they are.
    @ObservationIgnored public var checkBoxFinder: (Item, Point, _ reach: Double) -> Int? = { _, _, _ in nil }
    /// Set when a file or board card is double-clicked, for the app to open.
    public var activatedItem: UUID?
    /// Set when a line drawn from an item is let go over empty canvas.
    public internal(set) var connectedItemOffer: ConnectedItemOffer?
    /// The PDF page that words are being picked on.
    public internal(set) var passages: PassageSession?
    /// What a new board came with to show what it is for, until the person keeps it.
    public var examples: Examples?
    /// Where a passage is, just after going to it, for the app to show and then clear.
    public var spotlight: Spotlight?
    /// The table cell last tapped, as an index into its cells: the one typed into and formatted.
    public var editingCell = 0
    /// The cell the dragged item will go into when it is let go.
    public internal(set) var dropCell: CellAnchor?
    /// The frames the dragged items will be in when they are let go.
    public internal(set) var dropFrames: Set<UUID> = []
    var drag: Drag?
    var downPoint = Point.zero
    var lastMoveTime = 0.0
    /// What the Pencil has just written with Select or Pan chosen.
    @ObservationIgnored var writing: RecentWriting?
    /// The Pencil tap that chose the present selection, in case it turns out to have been a dot.
    @ObservationIgnored var lastTap: SelectingTap?
    /// Which touches count.
    @ObservationIgnored var touches = TouchGuard()
    /// For putting back what a hand did before the Pencil landed.
    @ObservationIgnored var beforeTouch: BeforeTouch?
    /// The lines gone along with the keyboard.
    @ObservationIgnored var trail = LineTrail()
    /// What a tap has just undone or redone, for the app to show and then clear.
    public var undoNote: UndoNote?

    public init(editor: Editor) {
        self.editor = editor
    }

    // MARK: Pointer

    public func pointerDown(at view: Point, time: Double, extending: Bool = false) {
        let p = viewport.toBoard(view)
        // Like typing, neatening is kept when attention moves elsewhere.
        finishNeatening()
        downPoint = view
        lastMoveTime = time
        editingItem = nil
        connectedItemOffer = nil
        if beginPassage(at: view, extending: extending) { return }
        switch tool {
        case .hand: drag = .pan(last: view)
        case .select: beginSelection(at: p, extending: extending)
        case .pen:
            var stroke = pens.stroke(began: time)
            stroke.points = [pens.point(p, at: 0)]
            drag = .draw(stroke)
        case .eraser: beginErasing(at: p)
        case .shape, .sticky, .text, .connector, .frame: beginCreating(at: p)
        case .lasso:
            editor.selection = []
            drag = .lasso([p])
        case .laser:
            laserTrail = [p]
            drag = .laser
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
            let isDragged = view.distance(to: downPoint) > Self.tapSlop
            dropCell = isDragged ? editor.cell(for: p) : nil
            dropFrames = isDragged && dropCell == nil ? editor.homesOfSelection : []
        case .resize(let handle, let frame, let angle): resize(handle, from: frame, turned: angle, to: p)
        case .marquee(let start):
            marquee = Rect(start, p)
            editor.select(in: Rect(start, p))
        case .draw(let stroke): extend(stroke, to: view, time: time)
        case .erase: editor.erase(at: p, radius: Self.hitSlop / viewport.zoom)
        case .create, .rotate, .end, .lasso, .laser, .tick, .cover, .passage: adjust(to: p)
        case .connect(let start, _, let arrow):
            liveStroke = nil
            marquee = nil
            connectorPreview = Connector(
                start: .init(point: start), end: .init(point: constrained(p, from: start), arrow: arrow))
        case nil: break
        }
    }

    /// One stroke from start to finish, so that its grain does not change when it is put on the board.
    private func extend(_ stroke: Stroke, to view: Point, time: Double) {
        let p = viewport.toBoard(view)
        if let last = stroke.points.last, Point(x: last.x, y: last.y).distance(to: p) < 0.5 / viewport.zoom { return }
        var longer = stroke
        longer.points.append(pens.point(p, at: time - stroke.createdAt))
        drag = .draw(longer)
        liveStroke = longer
        downPoint = view
        lastMoveTime = time
    }

    /// The line being dragged out by the connector tool.
    public private(set) var connectorPreview: Connector?

    public func pointerUp(at view: Point, time: Double) {
        let p = viewport.toBoard(view)
        defer {
            letGo()
            editor.endTransaction()
        }
        switch drag {
        case .create(let start): create(from: start, to: constrained(snapped(p), from: start))
        case .connect(let start, let item, let arrow):
            connect(start, item: item, to: constrained(p, from: start), arrow: arrow)
        case .draw(var stroke):
            if stroke.points.count == 1 { stroke.points.append(pens.point(p, at: time - stroke.createdAt)) }
            commit(stroke, heldStill: time - lastMoveTime > Self.holdTime)
        case .lasso(let points): editor.finishLasso(points + [p])
        case .move:
            if let dropCell { editor.put(in: dropCell) }
            if view.distance(to: downPoint) <= Self.tapSlop { pickCell(at: p) }
        case .tick, .cover, .pan, .laser, .passage: tap(at: view)
        case .resize, .marquee, .erase, .rotate, .end, nil: break
        }
    }

    /// Forgets the drag and all that is shown while it lasts.
    func letGo() {
        drag = nil
        marquee = nil
        liveStroke = nil
        connectorPreview = nil
        guides = (nil, nil)
        (lassoPath, laserTrail) = ([], [])
        (dropCell, dropFrames) = (nil, [])
    }

    public func doubleClick(at view: Point) {
        if tapWord(at: view) { return }
        // The first click has ticked it, which is all that is wanted.
        if checkBox(at: viewport.toBoard(view)) != nil { return }
        guard let item = item(at: viewport.toBoard(view)), !item.locked else {
            create(.text(TextBox(frame: textFrame(at: viewport.toBoard(view)))), edit: true)
            return
        }
        editor.select(item.id)
        // Two taps have opened a cover and closed it again. This is how to pick it up, to change or delete it.
        if item.isCover { return }
        pickCell(at: viewport.toBoard(view))
        open(item)
    }

    /// Opens an item for typing, or a card that stands for something else.
    func open(_ item: Item) {
        switch item.content {
        case .shape(let shape) where shape.plot != nil: askForGraph(in: item.id)
        case .shape, .sticky, .text, .link, .connector, .table: if !isReading { editingItem = item.id }
        case .file, .board: activatedItem = item.id
        case .ink, .picture: break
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

    /// Adds a finished stroke, turning it into a shape if it was held and looks like one,
    /// or erasing what it was scribbled over.
    /// Returns whether the stroke stayed on the board as ink.
    @discardableResult
    public func commit(_ stroke: Stroke, heldStill: Bool) -> Bool {
        if snapsToShapes, heldStill, let content = ShapeRecognizer.recognize(stroke) {
            editor.insert(content, select: false)
            return false
        }
        if scratchesToErase, editor.scratchOut(stroke, minimumSize: 40 / viewport.zoom) { return false }
        editor.addStroke(stroke)
        return true
    }
}
