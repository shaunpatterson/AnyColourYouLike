import AnyColourCanvas
import AnyColourCore
import AnyColourUI
import CoreGraphics
import Foundation

/// Each interactive step on its own: the edit, and drawing the canvas after it.
@MainActor
enum CanvasSteps {
    static func report(_ board: Board) async throws {
        print("\n\(board.title)")
        let extent = Exporter.contentRect(board) ?? Rect(x: 0, y: 0, width: 1, height: 1)
        let fit = Screen(board).fit(extent)
        for zoom in [1, 0.25, fit] {
            await reportView(board, zoom: zoom, middle: extent.center, name: zoom == fit ? "all" : "\(zoom)")
        }
        await reportEdits(board, middle: extent.center)
        try await reportFiles(board)
        print(String(format: "  process %.0f MB", footprintMB()))
    }

    /// Scrolling, zooming and dragging at one zoom.
    private static func reportView(_ board: Board, zoom: Double, middle: Point, name: String) async {
        let screen = Screen(board)
        let controller = screen.controller
        screen.show(middle, zoom: zoom)
        await measure("open to first frame, zoom \(name)", atMost: 1) { _ in screen.draw() }
        await measure("scroll, zoom \(name)", atMost: 60) { _ in
            controller.viewport.pan(by: Point(x: -6, y: -4))
            screen.draw()
        }
        screen.painter.isPinching = true
        await measure("pinch, zoom \(name)", atMost: 60) { step in
            controller.viewport.zoom(by: step < 30 ? 1.02 : 1 / 1.03, at: Point(x: 600, y: 400))
            screen.draw()
        }
        screen.painter.isPinching = false
        await measure("pinch comes to rest, zoom \(name)", atMost: 1) { _ in screen.draw() }
        screen.show(middle, zoom: zoom)
        screen.draw()
        await reportMove(
            screen, screen.item(near: middle) { if case .sticky = $0.content { true } else { false } }, "a note",
            zoom: name)
        await reportMove(
            screen, screen.item(near: middle) { if case .ink = $0.content { true } else { false } }, "a drawing",
            zoom: name)
    }

    private static func reportMove(_ screen: Screen, _ item: Item?, _ kind: String, zoom name: String) async {
        guard let item else { return }
        let controller = screen.controller
        controller.editor.selection = []
        let start = controller.viewport.toView(screen.grip(item))
        controller.pointerDown(at: start, time: 0)
        await measure("move \(kind), zoom \(name)", atMost: 60) { step in
            let offset = Double(step + 2) * 3
            controller.pointerMoved(to: Point(x: start.x + offset, y: start.y + offset / 2), time: 0)
            screen.draw()
        }
        controller.pointerUp(at: start, time: 1)
        await measure("undo moving \(kind), zoom \(name)", atMost: 1) { _ in
            controller.editor.undo()
            screen.draw()
        }
    }

    private static func reportEdits(_ board: Board, middle: Point) async {
        let screen = Screen(board)
        let (controller, editor) = (screen.controller, screen.controller.editor)
        screen.show(middle, zoom: 1)
        screen.draw()
        controller.tool = .pen
        controller.pointerDown(at: Point(x: 100, y: 100), time: 0)
        await measure("draw a stroke", atMost: 60) { step in
            controller.pointerMoved(
                to: Point(x: 100 + Double(step) * 5, y: 100 + 40 * sin(Double(step) / 5)), time: Double(step) / 120)
            screen.draw()
        }
        await measure("finish the stroke", atMost: 1) { _ in
            controller.pointerUp(at: Point(x: 400, y: 100), time: 1)
            screen.draw()
        }
        await measure("undo and redo, no drawing", atMost: 60) { step in
            step.isMultiple(of: 2) ? editor.undo() : editor.redo()
        }
        await measure("find what is under the pointer", atMost: 60) { step in
            _ = editor.hit(Point(x: middle.x + Double(step) * 7, y: middle.y), tolerance: 6)
        }
        editor.select(board.items[1].id)
        await measure("move an item, no drawing", atMost: 60) { _ in editor.move(by: Point(x: 1, y: 0)) }
        let outline = OutlineSession(controller: controller)
        await measure("change with the outline open, no drawing", atMost: 60) { _ in
            editor.move(by: Point(x: 1, y: 0))
            outline.refresh()
        }
        await measure("search the outline, no drawing", atMost: 20) { step in
            outline.query = step.isMultiple(of: 2) ? "remember" : "17"
        }
        outline.query = ""
        let frame = editor.addFrame(Rect(x: middle.x - 500, y: middle.y - 350, width: 1_000, height: 700))
        editor.beginTransaction()
        await measure("move a frame and what it holds", atMost: 60) { _ in
            editor.move(by: Point(x: 1, y: 0))
            screen.draw()
        }
        await measure("let go of the frame", atMost: 1) { _ in editor.endTransaction() }
        editor.selection = [frame]
        editor.removeFrames()
        editor.selectAll()
        await reportRoom(screen, middle)
        editor.selectAll()
        await measure("move everything, no drawing", atMost: 20) { _ in editor.move(by: Point(x: 1, y: 0)) }
    }

    /// Half of the board moves at every step.
    private static func reportRoom(_ screen: Screen, _ middle: Point) async {
        let controller = screen.controller
        controller.tool = .room
        let start = controller.viewport.toView(middle)
        await measure("press for room, everything beyond", atMost: 20) { _ in
            controller.pointerDown(at: start, time: 0)
            screen.draw()
        }
        await measure("make room, everything beyond", atMost: 60) { step in
            controller.pointerMoved(to: Point(x: start.x, y: start.y + Double(step + 4) * 3), time: 0)
            screen.draw()
        }
        await measure("let go of the room, everything beyond", atMost: 1) { _ in
            controller.pointerUp(at: start, time: 1)
            screen.draw()
        }
        controller.tool = .select
    }

    private static func reportFiles(_ board: Board) async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = BoardStore(url: url)
        try await store.save(board)
        var edited = board
        try await measure("autosave after one change", atMost: 10) { step in
            edited.items[0].meta.votes = step + 1
            try await store.save(edited)
        }
        try await measure("read from disk", atMost: 3) { _ in _ = try await BoardStore(url: url).load() }
    }
}

/// An iPad (A16) in landscape, without the iPad.
@MainActor
final class Screen {
    private static let size = CGSize(width: 1_180, height: 820)
    private static let pixelScale = 2.0

    let controller: CanvasController
    private let context: CGContext
    let painter = BenchPainter()

    init(_ board: Board) {
        controller = CanvasController(editor: Editor(board: board))
        let (width, height) = (Int(Self.size.width * Self.pixelScale), Int(Self.size.height * Self.pixelScale))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let bitmap = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { preconditionFailure("a plain bitmap can always be made") }
        bitmap.translateBy(x: 0, y: Double(height))
        bitmap.scaleBy(x: Self.pixelScale, y: -Self.pixelScale)
        context = bitmap
    }

    func fit(_ extent: Rect) -> Double {
        max(
            Viewport.zoomRange.lowerBound, min(Self.size.width / extent.width, Self.size.height / extent.height))
    }

    func show(_ middle: Point, zoom: Double) {
        controller.viewport = Viewport(
            origin: Point(
                x: middle.x - Self.size.width / 2 / zoom, y: middle.y - Self.size.height / 2 / zoom), zoom: zoom)
    }

    func item(near place: Point, where matches: (Item) -> Bool) -> Item? {
        controller.editor.board.items.filter(matches).min {
            $0.bounds.center.distance(to: place) < $1.bounds.center.distance(to: place)
        }
    }

    /// Somewhere that takes hold of the item.
    func grip(_ item: Item) -> Point {
        guard case .ink(let strokes) = item.content, let stroke = strokes.first else { return item.bounds.center }
        return stroke.boardPoints[stroke.points.count / 2]
    }

    func draw() {
        autoreleasepool {
            painter.paint(controller, size: Self.size, pixelScale: Self.pixelScale, in: context)
        }
    }
}
