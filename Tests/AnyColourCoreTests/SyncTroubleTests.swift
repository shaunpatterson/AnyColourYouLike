import Foundation
import Testing

@testable import AnyColourCore

/// Folders that are away, files that are late, damaged or not ours, and devices that stop part-way.
@Suite struct SyncTroubleTests {
    private let files = FileManager.default

    @Test func aBoardWaitsForItsPicturesThenShowsThem() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let asset = try await ipad.library.store(for: id).addAsset(Data("pixels".utf8))
        try await ipad.edit(id) { $0.items.append(syncedFile(asset)) }
        try await ipad.sync()

        // iCloud leaves a hidden placeholder where a file has yet to be downloaded.
        let there = try #require(try fixture.files(ending: ".bin").first)
        let placeholder = there.deletingLastPathComponent().appending(path: ".\(there.lastPathComponent).icloud")
        try files.moveItem(at: there, to: placeholder)
        #expect(try await mac.sync().waiting == 1)
        #expect(try await mac.names(id) == ["a", "b"])

        try files.moveItem(at: placeholder, to: there)
        #expect(try await mac.sync().waiting == 0)
        #expect(try await mac.board(id) == ipad.board(id))
        #expect(try await mac.library.store(for: id).asset(asset) == Data("pixels".utf8))

        // The last device to stop showing it removes it.
        try await mac.edit(id) { $0.items.removeLast() }
        try await fixture.settle(mac, ipad)
        #expect(try fixture.files(ending: ".bin").isEmpty)
        #expect(try await ipad.board(id).items.count == 2)
    }

    @Test func workGoesOnWhileTheFolderIsAway() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let away = fixture.base.appending(path: "Unplugged")
        try files.moveItem(at: fixture.folder, to: away)
        try await ipad.edit(id) { $0.reword("a", "offline") }
        await #expect(throws: SyncError.folderUnavailable) { try await ipad.sync() }
        #expect(!files.fileExists(atPath: fixture.folder.path), "a missing disk must not become an ordinary folder")
        #expect(try await ipad.names(id) == ["b", "offline"])
        try files.moveItem(at: away, to: fixture.folder)
        try await fixture.settle(ipad, mac)
        #expect(try await mac.names(id) == ["b", "offline"])
    }

    @Test func anEmptiedOrNewFolderIsFilledAgain() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try files.removeItem(at: fixture.shared)
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await fixture.settle(mac, ipad)
        #expect(try await mac.names(id) == ["b", "x"])
        #expect(await ipad.titles() == ["Plans"])
        let late = try fixture.device("late")
        try await late.sync()
        #expect(try await late.names(id) == ["b", "x"])
    }

    enum Damage: CaseIterable { case cutShort, empty, garbage }

    /// Whatever is wrong with a file, nothing changes here, and the owner's next sync puts it right.
    @Test(arguments: Damage.allCases, [".board", "index", ".bin"])
    func aDamagedFileIsSkippedAndLaterReplaced(_ damage: Damage, _ suffix: String) async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let before = Set(try fixture.contents().keys)
        let asset = try await ipad.library.store(for: id).addAsset(Data("pixels".utf8))
        try await ipad.edit(id) {
            $0.reword("a", "edited")
            $0.items.append(syncedFile(asset))
        }
        try await ipad.sync()
        let device = await ipad.engine.state.device.uuidString
        let file = try #require(
            try fixture.files(ending: suffix).first {
                suffix == "index" ? $0.path.contains(device) : !before.contains($0.path)
            })
        let good = try Data(contentsOf: file)
        switch damage {
        case .cutShort: try good.prefix(good.count / 2).write(to: file)
        case .empty: try Data().write(to: file)
        case .garbage: try Data("not a board, whatever its name says".utf8).write(to: file)
        }

        let report = try await mac.sync()
        #expect(report.problems.count == 1)
        #expect(try await mac.names(id) == ["a", "b"])
        #expect(await mac.titles() == ["Plans"])
        try await fixture.settle(ipad, mac)
        #expect(try await mac.board(id) == ipad.board(id))
        #expect(try await mac.names(id) == ["b", "edited", "f"])
    }

    @Test func anIndexFromANewerVersionIsLeftAlone() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let device = await ipad.engine.state.device.uuidString
        let file = try #require(try fixture.files(ending: "index").first { $0.path.contains(device) })
        var index = try SyncFile.index(in: Data(contentsOf: file))
        index.version = SyncIndex.formatVersion + 1
        let newer = try SyncFile.seal(index)
        try newer.write(to: file)
        let report = try await mac.sync()
        #expect(report.problems == ["Another device has a newer version of the app. Update this one to sync with it."])
        #expect(try Data(contentsOf: file) == newer)
        #expect(try await mac.names(id) == ["a", "b"])
    }

    @Test func aLargeBoardComesBackWhole() throws {
        var random = ShuffleGenerator(state: 1)
        let numbers = (0..<60_000).map { _ in Double(random.next() % 1_000_000) / 7 }
        let packed = try SyncFile.pack(numbers)
        #expect(packed.count > 200_000)
        #expect(try JSONDecoder().decode([Double].self, from: SyncFile.unpack(packed)) == numbers)
    }

    @Test(arguments: ["../../library", ""])
    func anIndexThatNamesFilesElsewhereIsRefused(name: String) throws {
        let good = String(repeating: "a", count: 64)
        for (file, asset, isFine) in [(good, good, true), (name, good, false), (good, name, false)] {
            let copy = SyncCopy(file: file, assets: [asset], seen: SyncVector(), overruled: [])
            let data = try SyncFile.seal(SyncIndex(catalog: SyncCatalog(), boards: [UUID(): copy]))
            #expect(((try? SyncFile.index(in: data)) != nil) == isFine)
        }
    }

    @Test func aBoardOthersWouldRefuseIsReportedInsteadOfSent() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) {
            $0.items.append(Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 1e9, height: 9)))))
        }
        #expect(try await ipad.sync().problems == ["“Plans” is too large to sync."])
        #expect(try await mac.sync().problems.isEmpty)
        #expect(try await mac.names(id) == ["a", "b"])
    }

    @Test func aCopiedLibraryBecomesADeviceOfItsOwn() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        // Such as an iPad set up from another's backup, sync memory included.
        try files.copyItem(at: ipad.root, to: fixture.base.appending(path: "twin"))
        let twin = try fixture.device("twin")
        try await ipad.edit(id) { $0.reword("a", "original") }
        try await twin.edit(id) { $0.reword("b", "twin") }
        try await fixture.settle(ipad, twin, mac)
        #expect(await twin.engine.state.device != ipad.engine.state.device)
        for device in [ipad, twin, mac] { #expect(try await device.names(id) == ["original", "twin"]) }
        #expect(try fixture.files(ending: "index").count == 3)
    }

    /// `state.json` is written last, so a crash leaves an older one beside newer boards and replicas.
    @Test func stoppingPartWayLosesAndRepeatsNothing() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let state = mac.root.appending(path: "Sync/state.json")
        let old = try Data(contentsOf: state)
        try await ipad.edit(id) {
            $0.reword("a", "x")
            $0.remove("b")
        }
        try await ipad.sync()
        try await mac.edit(id) { $0.items.append(Item(content: sharedBox(0, "mac"))) }
        try await mac.sync()
        try old.write(to: state)
        try await fixture.settle(try mac.relaunched(), ipad)
        #expect(try await ipad.names(id) == ["mac", "x"])
        #expect(try await mac.relaunched().board(id) == ipad.board(id))

        // Without any memory of past syncs it is a new device that happens to have the same boards.
        try files.removeItem(at: mac.root.appending(path: "Sync"))
        try await fixture.settle(try mac.relaunched(), ipad)
        #expect(try await ipad.names(id) == ["mac", "x"])
        #expect(await ipad.titles() == ["Plans"])
    }

    @Test func aMemoryOfImpossiblyManyChangesCountsAsNone() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let state = mac.root.appending(path: "Sync/state.json")
        let saved = try String(contentsOf: state, encoding: .utf8)
        let last = saved.replacing(/"clock":\d+/, with: #""clock":\#(Int.max)"#)
        #expect(last != saved)
        try Data(last.utf8).write(to: state)
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await fixture.settle(ipad, try mac.relaunched())
        #expect(try await mac.relaunched().names(id) == ["b", "x"])
    }

    @Test func aBoardOnScreenChangesOnlyThroughItsEditor() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await ipad.sync()

        // Being opened: read from disk, but not yet on screen.
        await mac.library.hold(id)
        #expect(try await mac.sync().waiting == 1)
        #expect(try await mac.names(id) == ["a", "b"])

        let library = mac.library
        let busy = SyncScreen { _, _ in .changed }
        #expect(try await mac.engine.sync(with: fixture.folder, screen: busy).waiting == 1)
        #expect(try await mac.names(id) == ["a", "b"])

        // The editor takes the change in, and somebody draws before it has been noted.
        let open = SyncScreen { merged, _ in
            var board = merged
            board.items.append(Item(content: sharedBox(5, "drawn meanwhile")))
            try? await library.save(board)
            return .taken
        }
        _ = try await mac.engine.sync(with: fixture.folder, screen: open)
        await mac.library.release(id)
        try await fixture.settle(mac, ipad)
        #expect(try await mac.names(id).contains("x"))
        #expect(try await ipad.board(id) == mac.board(id))
    }

    @Test func aBoardWithAMissingFileIsReportedAndTheOthersStillSync() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), _) = try await fixture.pair()
        let broken = try await ipad.newBoard("Broken", "c")
        try await ipad.edit(broken) { $0.items.append(syncedFile(String(repeating: "0", count: 64))) }
        _ = try await ipad.newBoard("Fine", "d")
        let report = try await ipad.sync()
        #expect(report.problems == ["“Broken” is missing a picture or file, so it was not synced."])
        #expect(try await mac.sync().waiting == 0, "nobody is told to expect it")
        #expect(await mac.titles() == ["Fine", "Plans"])
    }
}
