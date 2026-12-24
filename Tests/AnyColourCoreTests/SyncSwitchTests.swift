import Foundation
import Testing

@testable import AnyColourCore

extension SyncDevice {
    /// Turns sync on, as the app does for a folder somebody has chosen.
    func turnOn(with folder: URL) async throws {
        try await engine.begin()
        _ = try? await engine.sync(with: folder, screen: .blank)
    }

    func all() async -> Set<UUID> { Set(await library.index.boards.map(\.id)) }
    func living() async -> Set<UUID> { Set(await library.boards().map(\.id)) }
}

/// Turning sync on, off and on again, with every kind of folder. Boards are never fewer for it.
@Suite struct SyncSwitchTests {
    @Test(arguments: [false, true])
    func whatWasDeletedElsewhereWhileSyncWasOffStaysHere(forGood: Bool) async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.library.delete(id)
        if forGood { try await ipad.library.emptyRecentlyDeleted() }
        try await ipad.sync()
        try await mac.turnOn(with: fixture.folder)
        #expect(await mac.titles() == ["Plans"])
        try await fixture.settle(mac, ipad)
        for device in [mac, ipad] {
            #expect(await device.titles() == ["Plans"])
            #expect(try await device.names(id) == ["a", "b"])
        }
        // From now on they are in step, so deleting works as ever.
        try await ipad.library.delete(id)
        try await fixture.settle(ipad, mac)
        #expect(await mac.deletedTitles() == ["Plans"])
    }

    /// A deletion can arrive long after sync was turned on, by way of a device that was away.
    @Test func aDeletionThatArrivesLateDoesNotHoldEither() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.library.delete(id)
        try await ipad.library.emptyRecentlyDeleted()
        try await mac.turnOn(with: fixture.folder)
        try await fixture.settle(ipad, mac)
        #expect(await mac.titles() == ["Plans"])
        #expect(await ipad.titles() == ["Plans"])
    }

    @Test(arguments: [false, true])
    func whatWasDeletedHereWhileSyncWasOffIsNotDeletedElsewhere(forGood: Bool) async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await mac.library.delete(id)
        if forGood { try await mac.library.emptyRecentlyDeleted() }
        try await mac.turnOn(with: fixture.folder)
        try await fixture.settle(ipad, mac)
        for device in [mac, ipad] {
            #expect(await device.titles() == ["Plans"])
            #expect(try await device.names(id) == ["a", "b"])
        }
    }

    @Test func recentlyDeletedKeepsWhatWasDeletedForGoodElsewhere() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.library.delete(id)
        try await fixture.settle(ipad, mac)
        try await ipad.library.emptyRecentlyDeleted()
        try await ipad.sync()
        try await mac.turnOn(with: fixture.folder)
        try await fixture.settle(ipad, mac)
        #expect(await mac.deletedTitles() == ["Plans"])
    }

    @Test func whatAFolderHoldsIsKnownBeforeAnythingIsSynced() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        #expect(try await mac.engine.survey(fixture.folder) == SyncSurvey())
        #expect(!FileManager.default.fileExists(atPath: fixture.shared.path), "looking leaves nothing behind")
        for title in ["Plans", "Diary", "Old"] { _ = try await ipad.newBoard(title, "a") }
        _ = try await mac.newBoard("Mine", "b")
        try await ipad.sync()
        #expect(try await mac.engine.survey(fixture.folder) == SyncSurvey(boards: 3))
        #expect(await mac.titles() == ["Mine"])

        try await mac.turnOn(with: fixture.folder)
        let report = try await mac.sync()
        #expect(report.sent == (await mac.living()) && report.sent.count == 4 && report.inFolder == 4)
        try await ipad.sync()
        // Deleted by both, and by one who has not told the other yet.
        let old = try #require(await mac.library.boards().first { $0.title == "Old" })
        try await mac.library.delete(old.id)
        #expect(try await mac.sync().inFolder == 3)
        #expect(try await mac.engine.survey(fixture.folder) == SyncSurvey(boards: 3, alreadyHere: 3))

        for file in try fixture.files(ending: "index") { try Data("spoilt".utf8).write(to: file) }
        #expect(try await mac.engine.survey(fixture.folder) == SyncSurvey(isWhole: false))
        await #expect(throws: SyncError.folderUnavailable) {
            _ = try await mac.engine.survey(fixture.base.appending(path: "Nowhere"))
        }
    }

    @Test(arguments: 0..<12)
    func turningSyncOnAndOffNeverLeavesFewerBoards(seed: UInt64) async throws {
        var trial = try await SwitchTrial(seed: seed)
        for _ in 0..<6 { try await trial.round() }
    }
}

/// A device that turns sync on and off with one folder after another, while two others share one of them.
private struct SwitchTrial {
    let base: SyncFixture
    var mine: SyncDevice
    let others: [SyncDevice]
    let folders: [URL]
    var random: ShuffleGenerator
    private let files = FileManager.default

    init(seed: UInt64) async throws {
        base = try SyncFixture()
        random = ShuffleGenerator(state: seed)
        mine = try base.device("mine")
        others = [try base.device("ipad"), try base.device("mac")]
        folders = ["Shared", "Empty", "Foreign", "Gone"].map { [base] in base.base.appending(path: $0) }
        try files.createDirectory(at: folders[1], withIntermediateDirectories: true)
        try foreign(folders[2])
        for (name, device) in zip(["Mine", "Ours", "Theirs"], [mine] + others) {
            for number in 0..<2 { _ = try await device.newBoard("\(name) \(number)", "a", "b") }
        }
        try await base.settle(mine, others[0], others[1])
    }

    /// Somebody else's folder: things of another kind, and things under the names sync uses.
    private func foreign(_ folder: URL) throws {
        let inside = folder.appending(path: SyncFolder.name)
        try files.createDirectory(at: inside.appending(path: "devices/\(UUID())"), withIntermediateDirectories: true)
        try Data("photo".utf8).write(to: folder.appending(path: "IMG_0001.jpg"))
        try Data("not a folder".utf8).write(to: inside.appending(path: "assets"))
        try Data("not an index".utf8).write(to: inside.appending(path: "devices/\(UUID())"))
    }

    mutating func round() async throws {
        // Off: everybody goes on without this device.
        for _ in 0..<Int.random(in: 1...5, using: &random) {
            for device in [mine] + others { try await change(device) }
            for device in others where Bool.random(using: &random) { try await device.sync() }
        }
        if Int.random(in: 0..<4, using: &random) == 0 { try damage() }
        if Int.random(in: 0..<4, using: &random) == 0 { mine = try mine.relaunched() }

        let (all, living) = (await mine.all(), await mine.living())
        let folder = try #require(folders.randomElement(using: &random))
        try await mine.turnOn(with: folder)
        try await expect(all, living)
        for _ in 0..<2 {
            for device in others.shuffled(using: &random) { try await device.sync() }
            _ = try? await mine.engine.sync(with: folder, screen: .blank)
            try await expect(all, living)
        }
    }

    private func expect(_ all: Set<UUID>, _ living: Set<UUID>) async throws {
        #expect(await mine.living().isSuperset(of: living))
        #expect(await mine.all().isSuperset(of: all))
        // Those that are listed are really there.
        for id in living { #expect(try await mine.board(id).id == id) }
    }

    private mutating func change(_ device: SyncDevice) async throws {
        let boards = await device.all().sorted()
        guard let id = boards.randomElement(using: &random) else { return }
        switch Int.random(in: 0..<7, using: &random) {
        case 0: try await device.library.delete(id)
        case 1: try await device.library.deletePermanently(id)
        case 2: try await device.library.restore(id)
        case 3: try await device.library.setLocked(id, Bool.random(using: &random))
        case 4: _ = try await device.newBoard("New", "c")
        default: try await device.edit(id) { $0.scramble(1, using: &random) }
        }
    }

    /// A folder can lose anything, and a file can be cut short.
    private mutating func damage() throws {
        let paths = (try? files.subpathsOfDirectory(atPath: base.shared.path)) ?? []
        for path in paths.sorted() where Int.random(in: 0..<3, using: &random) == 0 {
            let url = base.shared.appending(path: path)
            guard let good = try? Data(contentsOf: url) else { continue }
            if Bool.random(using: &random) {
                try files.removeItem(at: url)
            } else {
                try good.prefix(good.count / 2).write(to: url)
            }
        }
        if Int.random(in: 0..<4, using: &random) == 0 {
            try Data("spoilt".utf8).write(to: mine.root.appending(path: "Sync/state.json"))
            mine = try mine.relaunched()
        }
    }
}
