import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

/// A view of the board, as a platform view would keep it.
@MainActor
final class Canvas {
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

/// How many pixels differ visibly.
///
/// PencilKit smooths edges a little differently, by up to 7 levels, depending on where the picture it was asked for
/// begins. Core Graphics cuts a line where the clip ends, and shades its edge by up to 9 levels otherwise than when it
/// draws the line whole: see `aClippedLineIsShadedALittleDifferently`. An edge drawn twice is off by far more.
func difference(_ a: [UInt8], _ b: [UInt8]) -> Int {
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
                (i..<(i + 3)).contains { abs(Int(a[$0]) - Int(b[$0])) > 9 }
            }
    }
}

public func scrawl(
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

/// What `write` puts in the file it is given.
func written(_ write: @Sendable (URL) async throws -> [ExportNote]) async throws -> Data {
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    _ = try await write(url)
    return try Data(contentsOf: url)
}

/// The board as an SVG file.
func svgData(_ board: Board, images: [String: Data]) async throws -> Data {
    try await written { try await BoardExport(board).svg(to: $0, files: images) { _ in } }
}

func ink(_ strokes: Stroke...) -> Item { Item(content: .ink(strokes)) }

public func box(_ x: Double, _ y: Double, _ color: RGBA, _ text: String = "") -> Item {
    Item(
        content: .shape(Shape(kind: .ellipse, frame: Rect(x: x, y: y, width: 90, height: 70), fill: color, text: text)))
}

/// Ink above and below other things, some touching and some not.
func crowded() -> Board {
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

@MainActor
extension Canvas {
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
