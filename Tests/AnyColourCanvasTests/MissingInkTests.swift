import AnyColourCore
import Foundation
import Synchronization
import Testing

@testable import AnyColourCanvas

/// A system that has no thread to lend until it is told to.
private final class Lender: Sendable {
    private let state = Mutex((isOpen: false, work: [@Sendable () -> Void]()))
    /// Something is asked of it.
    let asked: AsyncStream<Void>
    private let ask: AsyncStream<Void>.Continuation

    init() { (asked, ask) = AsyncStream.makeStream(of: Void.self) }

    func thread(waiting longPatience: Duration) -> SpareThread {
        SpareThread(patience: .milliseconds(0), longPatience: longPatience) { [self] work in
            let isOpen = state.withLock { state in
                if !state.isOpen { state.work.append(work) }
                return state.isOpen
            }
            // At once: a real queue on a busy machine is later than no patience at all, however often it is asked.
            if isOpen { work() }
            ask.yield()
        }
    }

    func open() {
        let waiting = state.withLock { state in
            state.isOpen = true
            defer { state.work = [] }
            return state.work
        }
        for work in waiting { work() }
    }
}

/// People give a file away without reading what was said about it, so it has all of the ink or there is none.
@MainActor
struct MissingInkTests {
    /// Ink, half of it under a cover if need be.
    private static func board(covered: Bool) -> Board {
        let editor = Editor(board: Board(title: "ink", items: [ink(scrawl(80, 80, ink: "crayon", width: 20, .red))]))
        if covered {
            let half = Rect(x: 60, y: 40, width: 60, height: 90)
            editor.insert(.shape(Shape(kind: .rectangle, frame: half, fill: .gray, stroke: nil)))
            editor.setCover(true)
        }
        return editor.board
    }

    enum Kind: CaseIterable {
        case pdf, png, print, coveredPDF, coveredSVG, coveredWebPage

        @MainActor
        func write(to url: URL) async throws -> [ExportNote] {
            let isCovered = [.coveredPDF, .coveredSVG, .coveredWebPage].contains(self)
            let board = MissingInkTests.board(covered: isCovered)
            let export = BoardExport(board, images: [:], covers: .covered)
            switch self {
            case .pdf, .coveredPDF: return try await export.pdf(to: url) { _ in }
            case .png: return try await export.png(to: url) { _ in }
            case .coveredSVG: return try await export.svg(to: url, files: [:]) { _ in }
            case .coveredWebPage: return try await export.webPage(to: url, files: [:], clips: [:]) { _ in }
            case .print:
                let sheets = PrintLayout(paper: .a4, way: .fitted).sheets(for: [
                    try #require(Exporter.contentRect(board))
                ])
                return try await export.print(try #require(sheets), to: url) { _ in }
            }
        }
    }

    @Test(arguments: Kind.allCases) func thereIsNoFileWithoutItsInk(_ kind: Kind) async throws {
        let folder = try ExportFolder()
        let old = Data("what was there".utf8)
        try old.write(to: folder.file("a"))
        await SpareThread.$current.withValue(Lender().thread(waiting: .milliseconds(50))) {
            await #expect(throws: Exporter.Failure.missingInk) { _ = try await kind.write(to: folder.file("a")) }
        }
        #expect(try folder.names == ["a"])
        #expect(try Data(contentsOf: folder.file("a")) == old)
    }

    @Test(arguments: Kind.allCases) func aFileWaitsForItsInk(_ kind: Kind) async throws {
        let folder = try ExportFolder()
        #expect(try await kind.write(to: folder.file("whole")).isEmpty)
        let lender = Lender()
        let notes = try await SpareThread.$current.withValue(lender.thread(waiting: .seconds(60))) {
            let writing = Task { try await kind.write(to: folder.file("late")) }
            for await _ in lender.asked { break }
            lender.open()
            return try await writing.value
        }
        #expect(notes.isEmpty)
        let sizes = try ["whole", "late"].map { try Data(contentsOf: folder.file($0)).count }
        #expect(abs(sizes[0] - sizes[1]) < sizes[0] / 20, "\(sizes)")
    }

    @Test(arguments: Kind.allCases) func theWaitCanBeCalledOff(_ kind: Kind) async throws {
        let folder = try ExportFolder()
        let lender = Lender()
        await SpareThread.$current.withValue(lender.thread(waiting: .seconds(60))) {
            let writing = Task { try await kind.write(to: folder.file("a")) }
            for await _ in lender.asked { break }
            writing.cancel()
            await #expect(throws: CancellationError.self) { _ = try await writing.value }
        }
        #expect(try folder.names.isEmpty)
    }

    @Test func whetherInkComesOutIsSeenFromAPicture() {
        #expect(InkRenderer.comesOut())
        SpareThread.$current.withValue(Lender().thread(waiting: .zero)) { #expect(!InkRenderer.comesOut()) }
    }

    @Test func aLibraryStopsAtTheBoardAndLeavesNothingOfIt() async throws {
        let folder = try ExportFolder()
        let library = try Library(root: folder.file("Library"))
        var board = try await library.create(title: "Plan")
        board.items = Self.board(covered: false).items
        try await library.save(board)
        try FileManager.default.createDirectory(at: folder.file("Chosen"), withIntermediateDirectories: false)
        await SpareThread.$current.withValue(Lender().thread(waiting: .milliseconds(50))) {
            await #expect(throws: WriteError.other("Some ink could not be drawn.")) {
                _ = try await LibraryExport(library) { board, _ in BoardExport(board) }.run(
                    into: folder.file("Chosen")
                ) { _ in }
            }
        }
        #expect(try FileManager.default.subpathsOfDirectory(atPath: folder.file("Chosen").path).isEmpty)
    }
}
