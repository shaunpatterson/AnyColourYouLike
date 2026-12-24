import Foundation
import Synchronization
import Testing

@testable import AnyColourCore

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

    /// Whenever the app is killed, the board opens with each file as it was or smaller, and never takes more room
    /// than before but for the one being written.
    @Test func itCanBeCutShortAnywhere() async throws {
        let fixture = try StorageFixture()
        var board = try await fixture.board("abc")
        try await fixture.library.snapshot(board.id, label: "Old")
        fixture.clock.pass(Self.month)
        board.items[0].content =
            StorageFixture.picture(
                try await fixture.library.store(for: board.id).addAsset(StorageFixture.bytes("d", 100)), x: 0
            ).content
        try await fixture.library.store(for: board.id).save(board)
        try await fixture.library.snapshot(board.id, label: "New")
        let extra = try await fixture.library.store(for: board.id).addAsset(StorageFixture.bytes("e", 100))
        board.items.append(StorageFixture.picture(extra, x: 1_000))
        try await fixture.library.store(for: board.id).save(board)

        let before = try fixture.size(of: board.id)
        let camera = try CrashCamera(root: fixture.root)
        await fixture.library.film(with: camera)
        try await fixture.shrink(board.id, removingBefore: fixture.clock.now - 60)
        await fixture.library.watch { _ in }
        var outcomes: Set<[Int]> = []
        for crash in try camera.pictures {
            let library = try Library(root: crash)
            let files = try allFiles(in: library.packageURL(for: board.id))
            #expect(files.values.reduce(0) { $0 + $1.count } < before + 12 << 10)
            let found = try await library.open(board.id)
            expectSame(found, board)
            outcomes.insert(try await fixture.sizes(of: found, in: library))
            for version in try await library.versions(of: board.id) {
                let old = try await library.restore(version: version.id, of: board.id)
                #expect(try await fixture.sizes(of: old, in: library) == [100, 100, 100], "\(version.label ?? "")")
            }
        }
        #expect(outcomes == [[100, 100, 100, 100], [100, 100, 100, 10]])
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
        await #expect(throws: Library.InUse.self) { try await fixture.shrink(board.id, removingBefore: nil) }
    }

    /// Moving a picture here while it is made smaller there keeps the move, whichever would have won.
    @Test(arguments: [true, false], [true, false])
    func aSmallerFileGivesWayToAChangeMadeElsewhere(shrinksFirst: Bool, shrinkerWins: Bool) async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let ids = [UUID(), UUID()].sorted()
        await ipad.engine.become(ids[shrinkerWins ? 1 : 0])
        await mac.engine.become(ids[shrinkerWins ? 0 : 1])
        let id = try await ipad.library.create(title: "Photos").id
        let store = await ipad.library.store(for: id)
        let assets = [
            try await store.addAsset(StorageFixture.bytes("a", 100)),
            try await store.addAsset(StorageFixture.bytes("b", 100)),
        ]
        try await ipad.edit(id) {
            $0.items = [StorageFixture.picture(assets[0], x: 0), StorageFixture.picture(assets[1], x: 200)]
        }
        try await fixture.settle(ipad, mac)

        await ipad.library.hold(id)
        let survey = try await ipad.library.survey(of: id, kind: StorageFixture.kind)
        _ = try await ipad.library.makeSmaller(
            id, survey.storage.files, removingBefore: .distantFuture, make: StorageFixture.smaller)
        await ipad.library.release(id)
        try await mac.edit(id) { board in
            guard case .picture(var picture) = board.items[0].content else { return }
            picture.frame.x = 5_000
            board.items[0].content = .picture(picture)
        }
        if shrinksFirst { try await fixture.settle(ipad, mac) } else { try await fixture.settle(mac, ipad) }

        for device in [ipad, mac] {
            let board = try await device.board(id)
            #expect(board.items[0].frame.x == 5_000)
            #expect(board.assets[0] == assets[0] && board.assets[1] != assets[1], "what nobody touched is smaller")
            for asset in board.assets { _ = try await device.library.store(for: id).asset(asset) }
        }
        #expect(try await ipad.board(id) == mac.board(id))
    }
}
