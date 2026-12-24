import Foundation
import Testing

@testable import AnyColourCore

/// Sends a board that has everything down every road a board can take, and expects to find all of it at the end.
///
/// Each road was written when there was less to carry. A field added later is easily forgotten on one of them, and
/// then somebody's work is lost without a word.
struct EverythingTests {
    private let base = FileManager.default.temporaryDirectory.appending(path: "everything-\(UUID())")

    /// Files are named after what is in them.
    private static let names = ["a", "b", "c"].map { BoardStore.hash(Data($0.utf8)) }

    private func with(_ body: (Library, Board) async throws -> Void) async throws {
        defer { try? FileManager.default.removeItem(at: base) }
        let library = try Library(root: base.appending(path: "Library"))
        try await body(library, try await fill(library))
    }

    /// Saves the board with files that it can show, and another board that one of its cards leads to.
    private func fill(_ library: Library) async throws -> Board {
        let other = try await library.create(title: "Other")
        let blank = try await library.create(title: "Everything")
        let store = await library.store(for: blank.id)
        let files = try await ["image", "pdf", "file"].asyncMap { try await store.addAsset(Data($0.utf8)) }
        var board = EverythingBoard(linkingTo: other.id, image: files[0], pdf: files[1], file: files[2]).board
        board.id = blank.id
        try await library.save(board)
        return board
    }

    private func expectFiles(of board: Board, in library: Library) async throws {
        let store = await library.store(for: board.id)
        for asset in board.assets { #expect(try await !store.asset(asset).isEmpty) }
        #expect(board.assets.count == 3)
    }

    private func expectSame(_ a: Board, _ b: Board, sourceLocation: SourceLocation = #_sourceLocation) {
        let found = EverythingBoard.differences(a, b)
        #expect(found.isEmpty, "\(found)", sourceLocation: sourceLocation)
    }

    @Test func theBoardReallyHasEverything() {
        let board = EverythingBoard(linkingTo: UUID(), image: Self.names[0], pdf: Self.names[1], file: Self.names[2])
            .board
        #expect(EverythingBoard.unused(in: board).isEmpty, "add these to EverythingBoard")
        #expect(EverythingBoard.kinds(in: board).count == 10)
    }

    @Test func savingAndOpening() async throws {
        try await with { _, board in
            let opened = try await Library(root: base.appending(path: "Library")).open(board.id)
            expectSame(opened, board)
        }
    }

    @Test func anOlderVersionOfItself() async throws {
        try await with { library, board in
            try await library.snapshot(board.id, label: "Before")
            var cleared = board
            cleared.items = []
            try await library.save(cleared)
            let version = try #require(try await library.versions(of: board.id).first { $0.label == "Before" })
            expectSame(try await library.restore(version: version.id, of: board.id), board)
            try await expectFiles(of: board, in: library)
        }
    }

    @Test func duplicatingTheBoard() async throws {
        try await with { library, board in
            var copy = try await library.duplicate(board.id)
            try await expectFiles(of: copy, in: library)
            (copy.id, copy.title) = (board.id, board.title)
            expectSame(copy, board)
        }
    }

    @Test func givingSomebodyACopy() async throws {
        try await with { library, board in
            let package = base.appending(path: "copy.anycolour")
            try await library.copy(board.id, to: package)
            let theirs = try Library(root: base.appending(path: "Theirs"))
            var received = try await theirs.importPackage(at: package, folder: nil)
            try await expectFiles(of: received, in: theirs)
            received.id = board.id
            expectSame(received, board)
        }
    }

    @Test func aPasswordAndBack() async throws {
        try await with { library, board in
            _ = try await library.encrypt(board.id, password: "correct horse")
            let later = try Library(root: base.appending(path: "Library"))
            _ = try await later.unlock(board.id, password: "correct horse")
            expectSame(try await later.open(board.id), board)
            try await expectFiles(of: board, in: later)
            try await later.decrypt(board.id)
            expectSame(try await later.open(board.id), board)
            try await expectFiles(of: board, in: later)
        }
    }

    @Test func backingUpAndRestoring() async throws {
        try await with { library, board in
            let folder = base.appending(path: "Backups")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let options = LibraryBackup.Options(maker: UUID(), keep: 3, includesLocked: true)
            let backup = try await LibraryBackup(library).make(in: folder, options) { _ in }
            let next = try Library(root: base.appending(path: "Next"))
            let report = try await LibraryBackup(next).restore(backup, boards: [board.id]) { _ in }
            #expect(report.restored == 1 && report.damaged.isEmpty)
            let id = try #require(await next.boards().first).id
            var restored = try await next.open(id)
            try await expectFiles(of: restored, in: next)
            restored.id = board.id
            expectSame(restored, board)
        }
    }

    @Test func syncingBothWays() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let board = try await fill(ipad.library)
        try await fixture.settle(ipad, mac)
        expectSame(try await mac.board(board.id), board)
        try await expectFiles(of: board, in: mac.library)
        // Every item is changed over there, one way or another, and comes back whole.
        try await mac.edit(board.id) { board in
            for i in board.items.indices { board.items[i].rotation += 0.25 }
        }
        try await fixture.settle(mac, ipad)
        expectSame(try await ipad.board(board.id), try await mac.board(board.id))
        #expect(EverythingBoard.unused(in: try await ipad.board(board.id)).isEmpty)
    }

    @Test func workingOnItWithSomebody() throws {
        let board = EverythingBoard(linkingTo: UUID(), image: Self.names[0], pdf: Self.names[1], file: Self.names[2])
            .board
        var host = Replica(sharing: board)
        var guest = try Replica(joining: host)
        expectSame(guest.shared, host.shared)
        let moved = guest.edit { editor in
            editor.selection = Set(editor.board.items.map(\.id))
            editor.move(by: Point(x: 5, y: 7))
        }
        try host.receive(moved)
        expectSame(host.shared, guest.shared)
        #expect(EverythingBoard.unused(in: host.shared).isEmpty)
    }

    @Test func duplicatingWhatIsOnIt() {
        var board = EverythingBoard(linkingTo: UUID(), image: Self.names[0], pdf: Self.names[1], file: Self.names[2])
            .board
        // What is on a locked layer stays as it is, and what is on a hidden one cannot be selected.
        board.layers[0].locked = false
        let editor = Editor(board: board)
        editor.selection = Set(board.items.map(\.id))
        editor.duplicate()
        var copies = board
        copies.items = editor.selectedWithContents
        #expect(EverythingBoard.unused(in: copies).isEmpty)
        #expect(copies.items.map(\.text) == board.items.map(\.text))
    }
}

private extension Sequence {
    func asyncMap<T>(_ transform: (Element) async throws -> T) async rethrows -> [T] {
        var result: [T] = []
        for element in self { result.append(try await transform(element)) }
        return result
    }
}
