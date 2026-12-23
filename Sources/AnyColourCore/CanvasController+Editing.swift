import Foundation

extension CanvasController {
    // MARK: Selection

    public func handle(at view: Point) -> Handle? {
        guard let frame = editor.selectionFrame else { return nil }
        return Handle.allCases.first {
            viewport.toView($0.point(in: frame)).distance(to: view) <= Self.handleSlop
        }
    }

    func beginSelection(at p: Point, extending: Bool) {
        if let handle = handle(at: viewport.toView(p)), let frame = editor.selectionFrame,
            editor.selectedItems.contains(where: { !$0.locked })
        {
            editor.beginTransaction()
            drag = .resize(anchor: handle.opposite.point(in: frame), frame: frame)
        } else if let item = editor.hit(p, tolerance: Self.hitSlop / viewport.zoom) {
            if extending {
                editor.select(item.id, extending: true)
            } else if !editor.selection.contains(item.id) {
                editor.select(item.id)
            }
            if let frame = editor.selectionFrame, editor.selection.contains(item.id), !item.locked {
                editor.beginTransaction()
                drag = .move(start: p, frame: frame)
            }
        } else {
            editor.selection = []
            drag = .marquee(start: p)
        }
    }

    func move(from start: Point, to p: Point, original: Rect) {
        guard let current = editor.selectionFrame else { return }
        var target = original.offsetBy(p - start)
        guides = (nil, nil)
        if snapsToGrid {
            target.x = snap(target.x)
            target.y = snap(target.y)
        } else if snapsToItems {
            alignToNeighbours(&target)
        }
        editor.move(by: Point(x: target.x - current.x, y: target.y - current.y))
    }

    /// Snaps edges and centres of the moving box to those of other items.
    func alignToNeighbours(_ target: inout Rect) {
        let limit = Self.hitSlop / viewport.zoom
        var best = (x: limit, y: limit)
        var shift = Point.zero
        for item in editor.board.items where !editor.selection.contains(item.id) {
            let other = item.frame
            for a in [other.minX, other.midX, other.maxX] {
                for b in [target.minX, target.midX, target.maxX] where abs(a - b) < best.x {
                    best.x = abs(a - b)
                    shift.x = a - b
                    guides.x = a
                }
            }
            for a in [other.minY, other.midY, other.maxY] {
                for b in [target.minY, target.midY, target.maxY] where abs(a - b) < best.y {
                    best.y = abs(a - b)
                    shift.y = a - b
                    guides.y = a
                }
            }
        }
        target = target.offsetBy(shift)
    }

    func snap(_ v: Double) -> Double { (v / Self.gridSpacing).rounded() * Self.gridSpacing }

    func snapped(_ p: Point) -> Point { snapsToGrid ? Point(x: snap(p.x), y: snap(p.y)) : p }

    // MARK: Creation

    func textFrame(at p: Point) -> Rect { Rect(x: p.x, y: p.y, width: 220, height: 44) }

    func create(_ content: Item.Content, edit: Bool) {
        tool = .select
        let id = editor.insert(content)
        if edit { editingItem = id }
    }

    func create(from start: Point, to end: Point) {
        let dragged = start.distance(to: end) * viewport.zoom > Self.tapSlop
        func frame(_ width: Double, _ height: Double) -> Rect {
            dragged
                ? Rect(start, end)
                : Rect(x: start.x - width / 2, y: start.y - height / 2, width: width, height: height)
        }
        switch tool {
        case .shape(let kind): create(.shape(Shape(kind: kind, frame: frame(160, 120))), edit: false)
        case .sticky: create(.sticky(Sticky(frame: frame(200, 200))), edit: true)
        case .text: create(.text(TextBox(frame: dragged ? Rect(start, end) : textFrame(at: start))), edit: true)
        case .select, .hand, .pen, .eraser, .connector: break
        }
    }

    func attachable(at p: Point) -> UUID? {
        let item = editor.hit(p, tolerance: Self.hitSlop / viewport.zoom)
        switch item?.content {
        case .shape, .sticky, .text, .picture, .table, .link: return item?.id
        case .ink, .connector, nil: return nil
        }
    }

    func connect(_ start: Point, item: UUID?, to end: Point, arrow: Bool) {
        guard start.distance(to: end) * viewport.zoom > Self.tapSlop else { return }
        let target = attachable(at: end)
        let connector = Connector(
            start: .init(item: item, point: start),
            end: .init(item: target == item ? nil : target, point: end, arrow: arrow), color: inkColor)
        create(.connector(connector), edit: false)
    }
}
