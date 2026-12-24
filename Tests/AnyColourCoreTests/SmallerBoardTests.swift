import Foundation
import Synchronization
import Testing

@testable import AnyColourCore

/// What a killed app left of a board: how many versions and files, and how many kilobytes each picture takes.
private struct Remains: Equatable {
    let versions: Int
    let objects: Int
    let sizes: [Int]
}

/// Making a board smaller.
@Suite struct SmallerBoardTests {
    private static let month = 31.0 * 24 * 60 * 60

    /// What is on a board is as it was, but for the files it is in.
    private func expectSame(_ board: Board, _ old: Board) {
        #expect(board.items.map(\.id) == old.items.map(\.id))
        #expect(board.items.map(\.frame) == old.items.map(\.frame))
        #expect(board.title == old.title)
    }

    @Test(arguments: [false, true])
    func aBoardFreesWhatWasPromisedAndLooksTheSame(isEncrypted: Bool) async throws {
        let fixture = try StorageFixture()
        var board = try await fixture.board("abc")
        board.items.append(StorageFixture.picture(board.assets[0], x: 900))
        try await fixture.library.store(for: board.id).save(board)
        await fixture.library.hold(board.id)
        if isEncrypted { _ = try await fixture.library.encrypt(board.id, password: StorageFixture.password) }
        let survey = try await fixture.survey(board.id)
        let expected = Dictionary(uniqueKeysWithValues: Set(board.assets).map { ($0, 12 << 10) })
        let promised = survey.saving(newSizes: expected, removingBefore: nil)
        #expect(promised > 200 << 10, "the one that is there twice counts once")

        let before = try fixture.size(of: board.id)
        let outcome = try await fixture.library.makeSmaller(
            board.id, survey.storage.files, removingBefore: nil, make: StorageFixture.smaller)
        #expect(outcome.stopped == nil && outcome.freed >= promised)
        #expect(outcome.freed == (try before - fixture.size(of: board.id)))
        let after = try await fixture.library.open(board.id)
        expectSame(after, board)
        #expect(after.assets.first == after.assets.last)
        #expect(try await fixture.sizes(of: after, in: fixture.library) == [10, 10, 10, 10])
        await fixture.library.release(board.id)
    }

    /// The large files stay as long as a version needs them, and then a smaller copy would only come on top.
    @Test func versionsThatKeepTheLargeFilesAreCountedAndHaveToGoFirst() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("ab")
        try await fixture.library.snapshot(board.id, label: "Before exam")
        fixture.clock.pass(Self.month)
        try await fixture.library.snapshot(board.id, label: nil)
        let sizes = Dictionary(uniqueKeysWithValues: board.assets.map { ($0, 10 << 10) })
        let (recent, all) = (fixture.clock.now - 60, Date.distantFuture)

        let survey = try await fixture.survey(board.id)
        #expect(survey.versions(before: recent) == ["Before exam"] && survey.versions(before: all).count == 2)
        #expect(survey.holders(of: Set(board.assets), removingBefore: nil) == 2)
        #expect(survey.holders(of: Set(board.assets), removingBefore: all) == 0)
        #expect(survey.saving(newSizes: sizes, removingBefore: nil) == 0)
        let promised = survey.saving(newSizes: sizes, removingBefore: recent)
        #expect((1..<10 << 10).contains(promised), "only the list of what was in the version")

        let before = try fixture.size(of: board.id)
        #expect(try await fixture.shrink(board.id, removingBefore: nil).freed == 0)
        #expect(try fixture.size(of: board.id) == before)
        #expect(try await fixture.shrink(board.id, removingBefore: recent).freed == promised)
        #expect(try await fixture.library.versions(of: board.id).count == 1)
        #expect(try await fixture.sizes(of: fixture.library.open(board.id), in: fixture.library) == [100, 100])

        let rest = try await fixture.survey(board.id).saving(newSizes: sizes, removingBefore: all)
        #expect(rest > 179 << 10)
        // A little goes to noting on each item what it was made from.
        #expect(try await fixture.shrink(board.id, removingBefore: all).freed > rest - 2_048)
        expectSame(try await fixture.library.open(board.id), board)
    }

    @Test func removingAVersionFreesWhatOnlyItHad() async throws {
        let fixture = try StorageFixture()
        var board = try await fixture.board("ab")
        try await fixture.library.snapshot(board.id, label: nil)
        board.items.removeLast()
        try await fixture.library.store(for: board.id).save(board)
        let saving = try await fixture.survey(board.id).saving(newSizes: [:], removingBefore: .distantFuture)
        #expect(saving > 100 << 10)
        #expect(try await fixture.shrink(board.id, removingBefore: .distantFuture) { _ in nil }.freed == saving)
        #expect(try await fixture.library.open(board.id) == board)
    }

    @Test func aVersionFromTheVeryMomentStays() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("a")
        try await fixture.library.snapshot(board.id, label: nil)
        #expect(try await fixture.survey(board.id).versions(before: fixture.clock.now).isEmpty)
        #expect(try await fixture.shrink(board.id, removingBefore: fixture.clock.now).freed == 0)
        #expect(try await fixture.library.versions(of: board.id).count == 1)
    }

    /// Changes within five minutes of a version make no other, but only while that one is there.
    @Test func theNextChangeKeepsAVersionOnceAllAreRemoved() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("a")
        try await fixture.library.snapshot(board.id, label: nil)
        try await fixture.shrink(board.id, removingBefore: .distantFuture)
        #expect(try await fixture.library.versions(of: board.id).isEmpty)
        fixture.clock.pass(60)
        try await fixture.library.save(fixture.library.open(board.id))
        #expect(try await fixture.library.versions(of: board.id).count == 1)
    }

    @Test func nothingGoesThatADamagedVersionMayNeed() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("a")
        let package = fixture.library.packageURL(for: board.id)
        let damaged = package.appending(path: "versions/\(UUID().uuidString).json")
        try Data("{".utf8).write(to: damaged, options: .atomic)
        let survey = try await fixture.survey(board.id)
        #expect(survey.holders(of: Set(board.assets), removingBefore: nil) == 1)
        #expect(survey.saving(newSizes: [board.assets[0]: 1], removingBefore: nil) == 0)
        #expect(try await fixture.shrink(board.id, removingBefore: nil).freed == 0)
        // It cannot say when it was made, but its file can.
        #expect(try await fixture.shrink(board.id, removingBefore: Date(timeIntervalSinceNow: -60)).freed == 0)
        #expect(try await fixture.shrink(board.id, removingBefore: .distantFuture).freed > 80 << 10)
        expectSame(try await fixture.library.open(board.id), board)
    }

    @Test func aCopyThatIsHardlySmallerIsNotTaken() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("ab")
        let outcome = try await fixture.shrink(board.id, removingBefore: nil) {
            StorageFixture.bytes("z", 95 + $0.items.count)
        }
        #expect(outcome.freed == 0)
        #expect(try await fixture.library.open(board.id) == board)
    }

    /// A board with four pictures and a film. An old version is all that needs one more picture; a new one needs the
    /// first three of the board.
    private func boardWithHistory(in fixture: StorageFixture) async throws -> Board {
        var board = try await fixture.board("abc")
        let store = await fixture.library.store(for: board.id)
        try await fixture.library.snapshot(board.id, label: "Old")
        fixture.clock.pass(Self.month)
        board.items[0].content.asset = try await store.addAsset(StorageFixture.bytes("d", 100))
        try await store.save(board)
        try await fixture.library.snapshot(board.id, label: "New")
        board.items.append(StorageFixture.picture(try await store.addAsset(StorageFixture.bytes("e", 100)), x: 1_000))
        board.items.append(StorageFixture.file(try await store.addAsset(StorageFixture.bytes("f", 200)), "film.mov"))
        try await store.save(board)
        return board
    }

    /// Whenever the app is killed, the board opens with each file as it was or smaller, and never takes more room
    /// than before but for the one being written.
    @Test func itCanBeCutShortAnywhere() async throws {
        let fixture = try StorageFixture()
        let board = try await boardWithHistory(in: fixture)
        let before = try fixture.size(of: board.id)
        let camera = try CrashCamera(root: fixture.root)
        await fixture.library.film(with: camera)
        try await fixture.shrink(board.id, removingBefore: fixture.clock.now - 60)
        await fixture.library.watch { _ in }

        var found: [Remains] = []
        for crash in camera.pictures {
            let library = try Library(root: crash)
            let files = try allFiles(in: library.packageURL(for: board.id))
            #expect(files.values.reduce(0) { $0 + $1.count } < before + 12 << 10)
            let opened = try await library.open(board.id)
            expectSame(opened, board)
            for (asset, old) in zip(opened.assets, board.assets) where asset != old {
                let data = try await library.store(for: board.id).asset(asset)
                #expect(data.starts(with: Data(old.prefix(8).utf8)), "it is a copy of what was there")
            }
            found.append(
                Remains(
                    versions: files.keys.count { $0.hasPrefix("versions/") },
                    objects: files.keys.count { $0.hasPrefix("objects/") },
                    sizes: try await fixture.sizes(of: opened, in: library)))
            #expect(
                try allFiles(in: library.packageURL(for: board.id)).keys.count { $0.hasPrefix("objects/") } == 5,
                "opening the board clears away what was left over")
            for version in try await library.versions(of: board.id) {
                let old = try await library.restore(version: version.id, of: board.id)
                #expect(try await fixture.sizes(of: old, in: library) == [100, 100, 100], "\(version.label ?? "")")
            }
        }
        let (whole, one, both) = ([100, 100, 100, 100, 200], [100, 100, 100, 100, 10], [100, 100, 100, 10, 10])
        #expect(
            found == [
                Remains(versions: 1, objects: 6, sizes: whole), Remains(versions: 1, objects: 5, sizes: whole),
                // The film, which is the largest: written, listed, and the old one deleted.
                Remains(versions: 1, objects: 6, sizes: whole), Remains(versions: 1, objects: 6, sizes: one),
                Remains(versions: 1, objects: 5, sizes: one),
                // The picture.
                Remains(versions: 1, objects: 6, sizes: one), Remains(versions: 1, objects: 6, sizes: both),
                Remains(versions: 1, objects: 5, sizes: both),
            ])
    }

    @Test func stoppingKeepsWhatIsDoneAndLeavesTheRest() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("abc")
        let asked = Mutex(0)
        let work = Task {
            try await fixture.shrink(board.id, removingBefore: nil) { file in
                let isSecond = asked.withLock { count in
                    count += 1
                    return count == 2
                }
                // As when Cancel is pressed while a file is being made.
                if isSecond { withUnsafeCurrentTask { $0?.cancel() } }
                return StorageFixture.smaller(file)
            }
        }
        let outcome = try await work.value
        #expect(outcome.stopped is CancellationError && outcome.freed > 80 << 10)
        #expect(
            try await fixture.sizes(of: fixture.library.open(board.id), in: fixture.library).sorted() == [10, 100, 100])
        let files = try FileManager.default.contentsOfDirectory(
            atPath: fixture.library.packageURL(for: board.id).appending(path: "objects").path)
        #expect(files.count == 3, "nothing is left lying about")
    }

    @Test func onceStoppedNoOtherFileIsTried() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("ab")
        let asked = Mutex(0)
        let work = Task {
            try await fixture.shrink(board.id, removingBefore: nil) { _ in
                asked.withLock { $0 += 1 }
                withUnsafeCurrentTask { $0?.cancel() }
                // As for a file that would hardly get smaller.
                return nil
            }
        }
        #expect(try await work.value.stopped is CancellationError)
        #expect(asked.withLock(\.self) == 1)
        #expect(try await fixture.library.open(board.id) == board)
    }

    /// Closing the board and waiting for sync come first, and Cancel can be pressed during those.
    @Test func stoppedBeforeItBeginsItRemovesNoVersion() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("a")
        try await fixture.library.snapshot(board.id, label: "Before exam")
        let work = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await fixture.shrink(board.id, removingBefore: .distantFuture)
        }
        let outcome = try await work.value
        #expect(outcome.stopped is CancellationError && outcome.freed == 0)
        #expect(try await fixture.library.versions(of: board.id).map(\.label) == ["Before exam"])
        #expect(try await fixture.library.open(board.id) == board)
    }

    @Test func aFullDiskLeavesTheBoardWhole() async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("ab")
        let outcome = try await fixture.shrink(board.id, removingBefore: nil) { _ in throw WriteError.full }
        #expect(outcome.stopped as? WriteError == .full && outcome.freed == 0)
        #expect(try await fixture.library.open(board.id) == board)
    }

    /// A board opened in the middle of it would still name files that are about to go.
    @Test func whoeverOpensTheBoardWaitsUntilItIsDone() async throws {
        let fixture = try StorageFixture()
        let (library, board) = (fixture.library, try await fixture.board("a"))
        let opening = Mutex<Task<[String], any Error>?>(nil)
        try await fixture.shrink(board.id, removingBefore: nil) { file in
            opening.withLock {
                $0 = Task {
                    await library.hold(board.id)
                    return try await library.open(board.id).assets
                }
            }
            for _ in 0..<1_000_000 where await library.held[board.id] != 2 { await Task.yield() }
            return StorageFixture.smaller(file)
        }
        let seen = try await #require(opening.withLock(\.self)).value
        #expect(try await library.open(board.id).assets == seen && seen != board.assets)
        // And one that is in use is left alone.
        await library.hold(board.id)
        let refusal = await #expect(throws: Library.InUse.self) {
            try await fixture.shrink(board.id, removingBefore: nil)
        }
        #expect(refusal?.localizedDescription.contains("Try again") == true)
    }
}
