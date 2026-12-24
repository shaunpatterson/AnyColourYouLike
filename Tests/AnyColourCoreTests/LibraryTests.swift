import Foundation
import Testing

@testable import AnyColourCore

private final class Shelf {
    let root = FileManager.default.temporaryDirectory.appending(path: "lib-\(UUID().uuidString)")

    deinit { try? FileManager.default.removeItem(at: root) }

    /// A new `Library` on the same folder is what the next launch of the app sees.
    func library(daysLater days: Double = 0) throws -> Library {
        try Library(root: root) { Date().addingTimeInterval(days * 86_400) }
    }

    func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: root.path).sorted() }
}

struct LibraryTests {
    private let shelf = Shelf()

    @Test func deletedBoardsArePurgedAfterThirtyDays() async throws {
        let library = try shelf.library()
        let old = try await library.create(title: "old")
        _ = try await library.create(title: "kept")
        try await library.delete(old.id)

        let soon = try shelf.library(daysLater: 29)
        #expect(await soon.boards(deleted: true).map(\.title) == ["old"])
        #expect(try await soon.open(old.id) == old, "it can still be brought back")
        let later = try shelf.library(daysLater: 31)
        #expect(await later.boards(deleted: true).isEmpty)
        #expect(await later.boards().map(\.title) == ["kept"])
        #expect(!FileManager.default.fileExists(atPath: library.packageURL(for: old.id).path))
    }

    @Test func removingAFolderKeepsWhatIsInItNowAndAfterARelaunch() async throws {
        let library = try shelf.library()
        let outer = try await library.createFolder(name: "outer")
        let middle = try await library.createFolder(name: "middle", parent: outer.id)
        let inner = try await library.createFolder(name: "inner", parent: middle.id)
        let other = try await library.createFolder(name: "other", parent: inner.id)
        _ = try await library.create(title: "b", folder: middle.id)
        try await library.renameFolder(outer.id, to: "Outside")
        #expect(try await shelf.library().folders.map(\.name) == ["Outside", "middle", "inner", "other"])
        try await library.deleteFolder(middle.id)
        for launch in [library, try shelf.library()] {
            #expect(await launch.boards().map(\.folder) == [outer.id])
            #expect(await launch.folders.map(\.id) == [outer.id, inner.id, other.id])
            #expect(await launch.folders.map(\.parent) == [nil, outer.id, inner.id])
        }
    }

    @Test func whatIsDeletedForGoodStaysDeleted() async throws {
        let library = try shelf.library()
        let board = try await library.create(title: "b")
        try await library.deletePermanently(board.id)
        #expect(try shelf.files() == ["library.json"])
        #expect(try await shelf.library().boards().isEmpty)
    }

    @Test func aDuplicateIsABoardOfItsOwnInTheSameFolder() async throws {
        let library = try shelf.library()
        _ = try await library.create(title: "Other")
        let folder = try await library.createFolder(name: "Work")
        var original = try await library.create(title: "Plan", folder: folder.id)
        original.items = [syncedFile(try await library.store(for: original.id).addAsset(Data("pixels".utf8)))]
        try await library.save(original)

        var copy = try await library.duplicate(original.id)
        #expect(copy.id != original.id && copy.title == "Plan copy" && copy.items == original.items)
        #expect(await library.boards().filter { $0.folder == folder.id }.count == 2)
        #expect(try await library.store(for: copy.id).asset(copy.assets[0]) == Data("pixels".utf8))
        copy.items = []
        try await library.save(copy)
        #expect(try await library.open(original.id) == original)
    }

    @Test func aCopyThatCannotBeFinishedLeavesNothingBehind() async throws {
        let library = try shelf.library()
        for missing in 0...1 {
            var board = try await library.create(title: "b")
            let store = await library.store(for: board.id)
            for name in ["one", "two"] { board.items.append(syncedFile(try await store.addAsset(Data(name.utf8)))) }
            try await library.save(board)
            let (files, boards) = (try shelf.files(), await library.boards())
            let file = library.packageURL(for: board.id).appending(path: "objects/\(board.assets[missing]).bin")
            try FileManager.default.removeItem(at: file)
            await #expect(throws: (any Error).self) { try await library.duplicate(board.id) }
            #expect(try shelf.files() == files)
            #expect(await library.boards() == boards)
        }
    }
}
