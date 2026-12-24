import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

/// A view of the board, as a platform view would keep it.
@MainActor
private final class Canvas {
    static let size = CGSize(width: 300, height: 210)

    let editor: Editor
    var frame: CanvasCache.Frame
    private let cache = CanvasCache()

    init(_ board: Board) {
        editor = Editor(board: board)
        frame = CanvasCache.Frame(
            editor: editor, viewport: Viewport(zoom: 0.7), size: Self.size, pixelScale: 2)
    }

    /// The next frame.
    func draw() throws -> [UInt8] { try Self.bytes { cache.draw(frame, in: $0) } }

    /// The same frame from somebody who has seen none before.
    func drawAfresh() throws -> [UInt8] { try Self.bytes { CanvasCache().draw(frame, in: $0) } }

    static func bytes(_ body: (CGContext) -> Void) throws -> [UInt8] {
        let (width, height) = (Int(size.width) * 2, Int(size.height) * 2)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext.screenBitmap(width: width, height: height, space: space))
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: 2, y: -2)
        body(context)
        let start = try #require(context.data)
        return Array(UnsafeRawBufferPointer(start: start, count: context.bytesPerRow * height))
    }
}

/// How many pixels differ visibly. PencilKit smooths edges a little differently, by up to 7 levels, depending on
/// where the picture it was asked for begins.
private func difference(_ a: [UInt8], _ b: [UInt8]) -> Int {
    guard a.count == b.count else { return .max }
    let stretch = 256
    return stride(from: 0, to: a.count, by: stretch).reduce(0) { sum, start in
        let bytes = start..<min(start + stretch, a.count)
        // Most of a picture is the same, and going through it byte by byte is slow in a debug build.
        let isSame = a.withUnsafeBytes { x in
            b.withUnsafeBytes { y in memcmp(x.baseAddress! + start, y.baseAddress! + start, bytes.count) == 0 }
        }
        if isSame { return sum }
        return sum
            + stride(from: start, to: bytes.upperBound, by: 4).count { i in
                (i..<(i + 3)).contains { abs(Int(a[$0]) - Int(b[$0])) > 8 }
            }
    }
}

private func scrawl(
    _ x: Double, _ y: Double, ink: String = "pen", width: Double = 6, _ color: RGBA = .black
) -> Stroke {
    Stroke(
        inkType: "com.apple.ink.\(ink)", color: color, createdAt: x, randomSeed: 3,
        points: (0..<14).map { i in
            StrokePoint(
                x: x + Double(i) * 7, y: y + 14 * sin(Double(i)), timeOffset: Double(i) / 100, width: width,
                height: width, opacity: 1, force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
        })
}

private func ink(_ strokes: Stroke...) -> Item { Item(content: .ink(strokes)) }

private func box(_ x: Double, _ y: Double, _ color: RGBA, _ text: String = "") -> Item {
    Item(
        content: .shape(Shape(kind: .ellipse, frame: Rect(x: x, y: y, width: 90, height: 70), fill: color, text: text)))
}

/// Ink above and below other things, some touching and some not.
private func crowded() -> Board {
    let layer = Layer(name: "notes")
    let small = Rect(x: 210, y: 40, width: 80, height: 40)
    var note = Item(content: .sticky(Sticky(frame: small, text: "too much text for a note this small")))
    note.meta.layer = layer.id
    var faded = ink(scrawl(20, 200, ink: "marker", width: 20, .red))
    faded.meta.opacity = 0.5
    var voted = box(300, 180, .green, "votes")
    voted.meta.votes = 2
    let a = box(30, 30, .blue, "a")
    let b = box(180, 190, .orange, "b")
    let line = Connector(start: .init(item: a.id, point: .zero), end: .init(item: b.id, point: .zero, arrow: true))
    return Board(
        title: "crowded",
        items: [
            ink(scrawl(40, 60), scrawl(60, 70, ink: "marker", width: 14, .yellow)), a, ink(scrawl(80, 80, .red)),
            ink(scrawl(90, 90, ink: "marker", width: 14, .green)), note, b, Item(content: .connector(line)),
            ink(scrawl(200, 60)), faded, voted,
            ink(scrawl(310, 200, ink: "pencil", width: 10)),
        ], layers: [layer])
}

/// Things that change the picture. Each leaves the canvas as a view would have it for the next frame.
@MainActor private let steps: [(name: String, act: (Canvas) -> Void)] = [
    ("move", { $0.select(1).editor.move(by: Point(x: 60, y: 35)) }),
    ("undo", { $0.editor.undo() }),
    ("move ink", { $0.select(2).editor.move(by: Point(x: 33.5, y: 21)) }),
    ("move ink by part of a pixel", { $0.select(2).editor.move(by: Point(x: 10.2, y: 0.3)) }),
    ("scroll", { $0.frame.viewport.pan(by: Point(x: -150, y: -40)) }),
    ("scroll far", { $0.frame.viewport.pan(by: Point(x: 900, y: 700)) }),
    ("scroll back", { $0.frame.viewport.pan(by: Point(x: -760, y: -665)) }),
    ("delete", { $0.select(3).editor.delete() }),
    ("undo deleting", { $0.editor.undo() }),
    ("hide a layer", { $0.editor.setLayer($0.editor.board.layers[0].id, hidden: true) }),
    ("show it", { $0.editor.setLayer($0.editor.board.layers[0].id, hidden: false) }),
    ("raise", { $0.select(0).editor.bringToFront() }),
    ("lower", { $0.select(5).editor.sendToBack() }),
    ("write", { $0.editor.addStroke(scrawl(100, 100, ink: "crayon", width: 9, .purple)) }),
    ("write more", { $0.editor.addStroke(scrawl(110, 110, ink: "marker", width: 12, .blue)) }),
    ("rub out", { $0.editor.erase(at: Point(x: 100, y: 100), radius: 8) }),
    ("colour", { $0.select(1, 2, 4).editor.setColor(.purple) }),
    ("someone else's change", { $0.changeElsewhere() }),
    ("edit text", { $0.frame.editing = $0.editor.board.items[4].id }),
    ("stop editing", { $0.frame.editing = nil }),
    ("paper", { $0.editor.setPaper(.grid) }),
    ("dark mode", { $0.frame.dark = true }),
    ("move while dark", { $0.select(1).editor.move(by: Point(x: 20, y: 0)) }),
    ("light mode", { $0.frame.dark = false }),
    ("draw", { $0.frame.extras = [ink(scrawl(60, 80, ink: "marker", width: 14, .red))] }),
    ("draw on", { $0.frame.extras = [ink(scrawl(75, 95, ink: "marker", width: 14, .red))] }),
    ("let go", { $0.frame.extras = [] }),
    ("zoom", { $0.frame.viewport.zoom(by: 0.6, at: Point(x: 100, y: 100)) }),
    ("move everything", { $0.selectAll().editor.move(by: Point(x: 15, y: 15)) }),
]

@MainActor
struct CanvasCacheTests {
    @Test func everyFrameLooksAsIfDrawnAfresh() async throws {
        try await Canvas(crowded()).expectNothingStale(after: steps)
    }

    @Test func oneFrameCanTakeInManyChanges() throws {
        let canvas = Canvas(crowded())
        _ = try canvas.draw()
        for (_, act) in steps { act(canvas) }
        #expect(try difference(canvas.draw(), canvas.drawAfresh()) == 0)
    }

    /// Ink is drawn in as few goes as possible, which must not show: here is each run of ink and each item by itself.
    @Test func drawingInkTogetherLooksTheSameAsDrawingItInTurn() throws {
        var board = crowded()
        board.showsGrid = false
        let area = Rect(x: 0, y: 0, width: Canvas.size.width, height: Canvas.size.height)
        let together = try Canvas.bytes { BoardRenderer(scale: 2).draw(board, visible: area, in: $0) }
        var runs: [[Item]] = []
        for item in board.items {
            let joins = [item, runs.last?.last].allSatisfy { item in
                if case .ink = item?.content { item?.meta == ItemMeta() } else { false }
            }
            if joins { runs[runs.count - 1].append(item) } else { runs.append([item]) }
        }
        let inTurn = try Canvas.bytes { context in
            for (i, run) in runs.enumerated() {
                var part = board
                part.items = run
                if i > 0 { part.background.a = 0 }
                BoardRenderer(scale: 2).draw(part, visible: area, in: context)
            }
        }
        let changed = difference(together, inTurn)
        #expect(changed == 0)
    }

    @Test func aStretchedPictureServesWhileZoomingAndTheRestIsSharp() throws {
        let canvas = Canvas(crowded())
        _ = try canvas.draw()
        canvas.frame.isZooming = true
        canvas.frame.viewport.zoom(by: 1.3, at: Point(x: 200, y: 150))
        let stretched = try canvas.draw()
        let sharp = try canvas.drawAfresh()
        let blank = try Canvas(Board(title: "")).draw()
        #expect(difference(stretched, sharp) > 0, "nothing was saved")
        #expect(difference(stretched, sharp) < difference(blank, sharp) / 2, "not the same picture")
        // An edit made meanwhile must not be forgotten.
        canvas.select(1).editor.delete()
        _ = try canvas.draw()
        canvas.frame.isZooming = false
        #expect(try difference(canvas.draw(), canvas.drawAfresh()) == 0)
    }

    @Test func zoomingOutNeverShowsAnEdgeWhereTheBoardGoesOn() throws {
        let canvas = Canvas(crowded())
        _ = try canvas.draw()
        canvas.frame.isZooming = true
        canvas.frame.viewport.zoom(by: 0.4, at: .zero)
        #expect(try difference(canvas.draw(), canvas.drawAfresh()) == 0, "drawn sharp when there is nothing to stretch")
    }

    @Test func aPictureAppearsWhenItArrives() throws {
        let picture = Item(content: .picture(Picture(frame: Rect(x: 50, y: 50, width: 100, height: 100), asset: "a")))
        let canvas = Canvas(Board(title: "t", items: [picture]))
        let before = try canvas.draw()
        let small = try #require(CGContext.screenBitmap(width: 8, height: 8, space: CGColorSpaceCreateDeviceRGB()))
        small.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        small.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        canvas.frame.images = ["a": try #require(small.makeImage())]
        let after = try canvas.draw()
        #expect(difference(before, after) > 15_000)
        #expect(try difference(after, canvas.drawAfresh()) == 0)
    }

    @Test func anItemCanBeShownChangedWithoutChangingTheBoard() throws {
        let canvas = Canvas(crowded())
        let before = try canvas.draw()
        var changed = canvas.editor.board.items[2]
        changed.content = .ink([scrawl(120, 20, .blue)])
        canvas.frame.extras = [changed]
        #expect(try difference(canvas.draw(), canvas.drawAfresh()) == 0)
        canvas.frame.extras = []
        #expect(try difference(canvas.draw(), before) == 0)
    }

    @Test func aTableAndWhatItsCellsHoldAreDrawnWhereTheyEndUp() async throws {
        var table = Table(frame: Rect(x: 20, y: 20, width: 160, height: 90), rows: 3, columns: 2)
        table.cells = ["a", "b", "c", "d", "e", "f"]
        let holder = Item(content: .table(table))
        let stack = [holder, box(250, 30, .red, "in a cell"), ink(scrawl(230, 150)), box(60, 130, .green, "below")]
        let canvas = Canvas(Board(title: "t", items: stack))
        let cell = CellAnchor(table: holder.id, row: 0, column: 1)
        try await canvas.expectNothingStale(after: [
            // The table grows to fit, over the green shape.
            ("put a shape in a cell", { $0.select(1).editor.put(in: cell) }),
            ("put ink in it too", { $0.select(2).editor.put(in: cell) }),
            ("move the table", { $0.select(0).editor.move(by: Point(x: 25, y: 15)) }),
            ("fill a cell", { $0.editor.updateTable(holder.id) { $0.restyle([3]) { $0.fill = .yellow } } }),
            ("widen a column", { $0.editor.updateTable(holder.id) { $0.setWidth(140, ofColumn: 0) } }),
            ("add a row", { $0.editor.insertRow(at: 0, in: holder.id) }),
            ("edit a cell", { ($0.frame.editing, $0.frame.editingCell) = (holder.id, 4) }),
            ("edit another", { $0.frame.editingCell = 5 }),
            ("stop editing", { $0.frame.editing = nil }),
            ("take the shape out", { $0.select(2).editor.move(by: Point(x: 90, y: 60)) }),
            ("undo", { $0.editor.undo() }),
            ("delete the table and its contents", { $0.select(0).editor.delete() }),
        ])
    }

    /// The writing is shown neater while the board stays as it is.
    @Test func neaterWritingFollowsItsPreview() async throws {
        let canvas = Canvas(crowded())
        func show(_ height: Double) {
            var neater = canvas.editor.board.items[2]
            neater.content = .ink([scrawl(80, height, .red)])
            canvas.frame.extras = [neater]
        }
        let before = try canvas.draw()
        let revision = canvas.editor.revision
        try await canvas.expectNothingStale(after: [
            ("begin", { _ in show(60) }), ("stronger", { _ in show(45) }), ("much stronger", { _ in show(20) }),
            ("give up", { $0.frame.extras = [] }),
        ])
        #expect(try canvas.editor.revision == revision && difference(canvas.draw(), before) == 0)
    }

    /// While a video plays on its card, what is in front of the card is drawn again over the video.
    @Test func whatIsInFrontOfAPlayingCardLooksAsItDoesOnTheBoard() throws {
        let card = Item(
            content: .file(FileCard(frame: Rect(x: 60, y: 40, width: 200, height: 150), asset: "v", name: "v.mov")))
        var board = Board(
            title: "t", items: [box(10, 10, .orange), card, ink(scrawl(100, 90, width: 9, .red)), box(150, 100, .blue)])
        board.showsGrid = false
        let area = Rect(x: 0, y: 0, width: Canvas.size.width, height: Canvas.size.height)
        let film = CGRect(x: 60, y: 40, width: 200, height: 150)
        func draw(front: Bool, _ items: [Item]) throws -> [UInt8] {
            try Canvas.bytes { context in
                var under = board
                under.items = items
                BoardRenderer(scale: 2).draw(under, visible: area, in: context)
                context.setFillColor(gray: 0.3, alpha: 1)
                context.fill(film)
                if front { BoardRenderer(scale: 2).draw(board, inFrontOf: card, visible: area, in: context) }
            }
        }
        let playing = try draw(front: true, board.items)
        let inFront = try difference(playing, draw(front: false, board.items))
        #expect(inFront > 5_000, "the shape and the ink show over the film")
        // Moving the shape away through the editor leaves only the ink in front.
        let editor = Editor(board: board)
        editor.selection = [board.items[3].id]
        editor.move(by: Point(x: 500, y: 0))
        board = editor.board
        let inkOnly = try difference(draw(front: true, board.items), draw(front: false, board.items))
        #expect(inkOnly > 0 && inkOnly < inFront / 2)
    }

    @Test(arguments: [1e300, -.infinity, .nan])
    func aViewSentNowhereDrawsNothingAndRecovers(place: Double) throws {
        let canvas = Canvas(crowded())
        canvas.frame.viewport.origin = Point(x: place, y: place)
        _ = try canvas.draw()
        canvas.frame.viewport.origin = .zero
        #expect(try difference(canvas.draw(), canvas.drawAfresh()) == 0)
    }

    @Test func shadowsFallDownwards() throws {
        var board = Board(
            title: "t", items: [Item(content: .sticky(Sticky(frame: Rect(x: 100, y: 50, width: 100, height: 100))))])
        board.showsGrid = false
        let canvas = Canvas(board)
        canvas.frame.viewport.zoom = 1
        let bytes = try canvas.draw()
        func shade(_ x: Int, _ y: Int) -> UInt8 { bytes[(y * 2 * Int(Canvas.size.width) * 2 + x * 2) * 4] }
        #expect(shade(150, 153) < shade(150, 47))
    }
}

@MainActor
private extension Canvas {
    /// Each step has to show, and to look as if everything had been drawn afresh.
    func expectNothingStale(after steps: [(name: String, act: (Canvas) -> Void)]) async throws {
        var last = try draw()
        #expect(try difference(last, drawAfresh()) == 0)
        for (name, act) in steps {
            // Drawing is main actor only, and so are other tests, some of which are waiting for something.
            await Task.yield()
            act(self)
            let next = try draw()
            #expect(difference(next, last) > 0, "\(name) should show")
            let stale = try difference(next, drawAfresh())
            #expect(stale == 0, "\(name) left something stale")
            last = next
        }
    }

    func select(_ positions: Int...) -> Canvas {
        editor.selection = Set(positions.map { editor.board.items[$0].id })
        return self
    }

    func selectAll() -> Canvas {
        editor.selectAll()
        return self
    }

    /// Another person moves one item, removes one and adds one underneath.
    func changeElsewhere() {
        var remote = editor.board
        remote.items[1].frame = remote.items[1].frame.offsetBy(Point(x: 50, y: 60))
        remote.items.removeLast()
        remote.items.insert(box(120, 120, .yellow, "theirs"), at: 0)
        editor.integrate(remote)
    }
}
