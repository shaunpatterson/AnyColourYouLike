import Foundation
import Testing

@testable import AnyColourCore

private func stroke(x: Double) -> Stroke {
    Stroke(
        inkType: "com.apple.ink.pen", color: RGBA(r: 1.09, g: -0.2, b: 0), createdAt: 1_700_000_000.25,
        mask: .init(evenOdd: true, elements: [.move(x: 0, y: 0), .quad(cx: 1, cy: 2, x: 3, y: 4), .close]),
        randomSeed: 4_000_000_000,
        points: [
            StrokePoint(
                x: x, y: 2, timeOffset: 0.1, width: 3, height: 3, opacity: 1, force: 0.5,
                azimuth: 0.2, altitude: 1.2, secondaryScale: 1, threshold: 0)
        ])
}

/// Spike 4: ink between two shapes and under a sticky note.
private func layeredBoard() -> Board {
    let shape = Shape(kind: .ellipse, frame: Rect(x: 0, y: 0, width: 10, height: 10), fill: .blue)
    let layer = Layer(name: "Notes")
    var board = Board(
        title: "Layers",
        items: [
            Item(content: .shape(shape), rotation: 0.5),
            Item(content: .ink([stroke(x: 1)]), locked: true, group: UUID(), meta: ItemMeta(votes: 2, comment: "ink")),
            Item(content: .shape(shape), locked: true, group: UUID(), meta: ItemMeta(layer: layer.id)),
            Item(content: .ink([stroke(x: 9)])),
            Item(content: .sticky(Sticky(frame: shape.frame, text: "on top ✏️", color: RGBA(r: 1, g: 1, b: 0)))),
            Item(content: .table(Table(frame: shape.frame, rows: 1, columns: 1))),
        ],
        background: .green, showsGrid: false, scenes: [BoardScene(name: "Start", rect: shape.frame)], layers: [layer])
    board.paper = .lines
    return board
}

private func withTemporaryBoard(_ body: (URL) async throws -> Void) async throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
    defer {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        try? FileManager.default.removeItem(at: url)
    }
    try await body(url)
}

private func chunks(_ board: URL) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(at: board.appending(path: "objects"), includingPropertiesForKeys: nil)
}

@Test func reloadKeepsZOrderAndEveryField() async throws {
    try await withTemporaryBoard { url in
        let board = layeredBoard()
        try await BoardStore(url: url).save(board)
        #expect(try await BoardStore(url: url).load() == board)
    }
}

@Test func saveThatFailsBeforeTheManifestKeepsThePreviousBoard() async throws {
    try await withTemporaryBoard { url in
        let store = BoardStore(url: url)
        let original = layeredBoard()
        try await store.save(original)

        var edited = original
        edited.items.append(Item(content: .ink([stroke(x: 42)])))
        // `objects/` stays writable, so the new chunk lands but the manifest cannot be replaced.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: url.path)
        await #expect(throws: (any Error).self) { try await store.save(edited) }

        #expect(try await BoardStore(url: url).load() == original)
    }
}

@Test func aSaveThatFailsLeavesNoHalfWrittenFiles() async throws {
    try await withTemporaryBoard { url in
        // Nothing can take the place of a folder that is in the way.
        let manifest = url.appending(path: "manifest.json")
        try FileManager.default.createDirectory(at: manifest, withIntermediateDirectories: true)
        try Data().write(to: manifest.appending(path: "in the way"))
        await #expect(throws: (any Error).self) { try await BoardStore(url: url).save(layeredBoard()) }
        #expect(try !FileManager.default.contentsOfDirectory(atPath: url.path).contains { $0.hasSuffix(".tmp") })
    }
}

/// Drawing divides by the number of rows and columns, and reads a cell for each.
@Test(arguments: [(0, 0), (-1, -1), (0, 5), (2, 1), (1 << 32, 2)])
func aTableOfAnImpossibleSizeIsRefused(rows: Int, columns: Int) async throws {
    try await withTemporaryBoard { url in
        var table = Table(frame: Rect(x: 0, y: 0, width: 9, height: 9), rows: 1, columns: 1)
        (table.rows, table.columns) = (rows, columns)
        table.cells = rows == 0 ? [] : [""]
        let item = Item(content: .table(table))
        try await BoardStore(url: url).save(Board(title: "t", items: [item]))
        await #expect(throws: BoardStoreError.invalidItem(item.id)) { _ = try await BoardStore(url: url).load() }
    }
}

@Test func saveRestoresAChunkThatWentMissing() async throws {
    try await withTemporaryBoard { url in
        let store = BoardStore(url: url)
        let board = layeredBoard()
        try await store.save(board)
        for chunk in try chunks(url) { try FileManager.default.removeItem(at: chunk) }
        try await store.save(board)
        #expect(try await BoardStore(url: url).load() == board)
    }
}

@Test func alteredChunkIsRejected() async throws {
    try await withTemporaryBoard { url in
        try await BoardStore(url: url).save(layeredBoard())
        try Data("[]".utf8).write(to: try #require(try chunks(url).first))
        await #expect(throws: BoardStoreError.self) { _ = try await BoardStore(url: url).load() }
    }
}

@Test(arguments: ["../../secret", String(repeating: "/", count: 64), ""])
func chunkNameCannotLeaveTheBoard(name: String) async throws {
    try await withTemporaryBoard { url in
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let manifest = """
            {"version":1,"id":"\(UUID())","title":"x","background":{"r":1,"g":1,"b":1,"a":1},"showsGrid":true,
            "scenes":[],"items":[{"id":"\(UUID())","locked":false,"ink":"\(name)"}]}
            """
        try Data(manifest.utf8).write(to: url.appending(path: "manifest.json"))
        await #expect(throws: BoardStoreError.invalidChunkName(name)) {
            _ = try await BoardStore(url: url).load()
        }
    }
}

@Test func newerFormatIsReportedNotMisread() async throws {
    try await withTemporaryBoard { url in
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(#"{"version":2,"layers":[]}"#.utf8).write(to: url.appending(path: "manifest.json"))
        await #expect(throws: BoardStoreError.unsupportedVersion(2)) {
            _ = try await BoardStore(url: url).load()
        }
    }
}

/// A sum of two such numbers is not a number, and a board with one of those in it can never be saved again.
@Test func aBoardWithNumbersPastAnyUseIsRefused() async throws {
    try await withTemporaryBoard { url in
        try await BoardStore(url: url).save(layeredBoard())
        let manifest = url.appending(path: "manifest.json")
        let text = try String(contentsOf: manifest, encoding: .utf8)
        try Data(text.replacing(#""width":10"#, with: #""width":1e308"#).utf8).write(to: manifest)
        await #expect(throws: DecodingError.self) { _ = try await BoardStore(url: url).load() }
    }
    // Nor is one written, which would leave nothing that can be opened.
    try await withTemporaryBoard { url in
        let store = BoardStore(url: url)
        let whole = layeredBoard()
        try await store.save(whole)
        let far = Rect(x: 1e300, y: 0, width: 10, height: 10)
        for content in [Item.Content.ink([stroke(x: 1e300)]), .sticky(Sticky(frame: far))] {
            await #expect(throws: DecodingError.self) {
                try await store.save(Board(title: "Far", items: [Item(content: content)]))
            }
        }
        #expect(try await BoardStore(url: url).load() == whole)
    }
}
