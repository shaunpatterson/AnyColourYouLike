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

    @Test func boardsAreListedByDateOrTitleAndFoundByWhatTheySay() async throws {
        let library = try shelf.library()
        var ids: [String: UUID] = [:]
        for (title, words) in [("Plan 10", "secret garden"), ("plan 9", "budget"), ("Alps", "a Garden shed")] {
            var board = try await library.create(title: title)
            board.items = [memo(words)]
            try await library.save(board)
            ids[title] = board.id
        }
        #expect(await library.boards().map(\.title) == ["Alps", "plan 9", "Plan 10"], "newest first")
        #expect(await library.boards(sortedBy: .title).map(\.title) == ["Alps", "plan 9", "Plan 10"])
        try await library.save(try await library.open(try #require(ids["Plan 10"])))
        #expect(await library.boards().map(\.title) == ["Plan 10", "Alps", "plan 9"])
        #expect(await library.search("garden").map(\.title) == ["Plan 10", "Alps"])

        try await library.setLocked(try #require(ids["Plan 10"]), true)
        #expect(await library.search("GARDEN").map(\.title) == ["Alps"], "what a locked board says is not given away")
        try await library.setTags(try #require(ids["plan 9"]), ["#home,garden", "Garden"])
        #expect(await library.search("#garden").map(\.title) == ["plan 9"])
        #expect(await library.boards(sortedBy: .title)[1].tags == ["home", "garden"])
        #expect(await library.search("plan").map(\.title) == ["Plan 10", "plan 9"])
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
        // Files are copied in no fixed order, so some tries fail at the first and some half way.
        for attempt in 0..<8 {
            var board = try await library.create(title: "b")
            let store = await library.store(for: board.id)
            for name in ["one", "two"] { board.items.append(syncedFile(try await store.addAsset(Data(name.utf8)))) }
            try await library.save(board)
            let (files, boards) = (try shelf.files(), await library.boards())
            let file = library.packageURL(for: board.id).appending(path: "objects/\(board.assets[attempt % 2]).bin")
            try FileManager.default.removeItem(at: file)
            await #expect(throws: (any Error).self) { try await library.duplicate(board.id) }
            #expect(try shelf.files() == files)
            #expect(await library.boards() == boards)
        }
    }
}
