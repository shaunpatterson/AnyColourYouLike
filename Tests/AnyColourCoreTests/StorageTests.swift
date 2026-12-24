import Foundation
import Testing

@testable import AnyColourCore

/// What takes the space.
@Suite struct StorageTests {
    /// A board with one of everything, a version that has a picture of its own, and a picture nobody uses.
    private func mixed(in fixture: StorageFixture) async throws -> Board {
        var board = try await fixture.board("ab")
        let store = await fixture.library.store(for: board.id)
        let point = StrokePoint(
            x: 1, y: 2, timeOffset: 0, width: 3, height: 3, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
        let strokes = (0..<200).map {
            Stroke(inkType: "ink", color: .black, createdAt: Double($0), randomSeed: 1, points: [point])
        }
        let gone = try await store.addAsset(StorageFixture.bytes("g", 70))
        board.items.append(StorageFixture.picture(gone, x: 900))
        try await store.save(board)
        try await fixture.library.snapshot(board.id, label: "With a picture")
        board.items.removeLast()
        var page = Picture(frame: Rect(x: 0, y: 400, width: 9, height: 9), asset: "")
        (page.asset, page.page) = (try await store.addAsset(StorageFixture.bytes("p", 40)), 2)
        let film = try await store.addAsset(StorageFixture.bytes("f", 300))
        let talk = try await store.addAsset(StorageFixture.bytes("t", 30))
        let notes = try await store.addAsset(StorageFixture.bytes("n", 20))
        board.items += [
            Item(content: .ink(strokes)), Item(content: .picture(page)), StorageFixture.file(film, "film.mov"),
            StorageFixture.file(talk, "talk"), StorageFixture.file(notes, "notes.txt"),
            // The same picture again, and one whose file is missing.
            StorageFixture.picture(board.assets[0], x: 1_200),
            StorageFixture.picture(String(repeating: "0", count: 64), x: 1_400),
        ]
        try await store.save(board)
        _ = try await store.addAsset(StorageFixture.bytes("u", 10))
        return board
    }

    @Test(arguments: [false, true])
    func thePartsAddUpToWhatIsOnTheDisk(isEncrypted: Bool) async throws {
        let fixture = try StorageFixture()
        let board = try await mixed(in: fixture)
        if isEncrypted { _ = try await fixture.library.encrypt(board.id, password: StorageFixture.password) }
        let found = try await fixture.library.storage(of: board.id, kind: StorageFixture.kind)
        #expect(found.total == (try fixture.size(of: board.id)))
        #expect(await fixture.library.storage().boards[board.id] == found.total)
        let expected: [StoragePart: Int] = [
            .pictures: 200, .video: 300, .sound: 30, .files: 20, .pdfs: 40,
            // The picture only the version has, and the one nobody uses, which locking the board leaves behind too.
            .versions: 80,
        ]
        for (part, kilobytes) in expected {
            let bytes = try #require(found.parts[part])
            #expect((kilobytes << 10..<(kilobytes + 6) << 10).contains(bytes), "\(part) takes \(bytes)")
        }
        #expect(try #require(found.parts[.drawing]) > 1_000)
        #expect(found.files.map(\.part) == [.video, .pictures, .pictures, .pdfs, .sound, .files])
        #expect(found.files.contains { $0.items.count == 2 }, "a picture that is there twice is one file")
    }

    @Test func everythingInTheLibraryIsCountedOnce() async throws {
        let fixture = try StorageFixture()
        let (a, b) = (try await fixture.board("a"), try await fixture.board("bc"))
        try await fixture.library.delete(a.id)
        try StorageFixture.bytes("x", 5).write(to: fixture.root.appending(path: "Handwriting.json"), options: .atomic)
        let found = await fixture.library.storage()
        #expect(found.boards == [a.id: try fixture.size(of: a.id), b.id: try fixture.size(of: b.id)])
        #expect(found.total == (try allFiles(in: fixture.root).values.reduce(0) { $0 + $1.count }))
        #expect(found.rest > 5 << 10)
        #expect(try #require(fixture.library.freeSpace) > 0)
    }

    /// Files that may not be read at all have a size all the same.
    @Test func fiveHundredBoardsAreMeasuredInASecondWithoutOpeningAFile() async throws {
        let fixture = try StorageFixture()
        let files = FileManager.default
        for _ in 0..<500 {
            let package = fixture.library.packageURL(for: UUID())
            for name in ["manifest.json", "objects/a.bin", "objects/b.json", "versions/c.json"] {
                let url = package.appending(path: name)
                try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                #expect(
                    files.createFile(atPath: url.path, contents: Data(count: 100), attributes: [.posixPermissions: 0]))
            }
        }
        var found: LibraryStorage?
        let time = await ContinuousClock().measure { found = await fixture.library.storage() }
        #expect(found?.boards.count == 500)
        #expect(found?.boards.values.allSatisfy { $0 == 400 } == true)
        #expect(time < .seconds(1))
    }

    @Test func whatACoverHidesIsMarked() async throws {
        let fixture = try StorageFixture()
        var board = try await fixture.board("ab")
        var cover = Item(content: .shape(Shape(kind: .rectangle, frame: Rect(x: -5, y: -5, width: 120, height: 120))))
        cover.meta.cover = true
        board.items.append(cover)
        try await fixture.library.save(board)
        let found = try await fixture.library.storage(of: board.id, kind: StorageFixture.kind)
        #expect(found.files.filter(\.isCovered).map(\.asset) == [board.assets[0]])
    }

    struct ShownPicture {
        /// Width and height in pixels, and on the board.
        let pixels: [Int]
        let size: [Double]
        /// The longest side it has to keep; `nil` when it is all needed.
        let side: Int?

        init(_ pixels: [Int], _ size: [Double], _ side: Int?) {
            (self.pixels, self.size, self.side) = (pixels, size, side)
        }
    }

    @Test(arguments: [
        ShownPicture([4_032, 3_024], [400, 300], 2_048), ShownPicture([8_000, 4_000], [2_000, 1_000], 4_000),
        ShownPicture([1_000, 9_000], [500, 4_500], nil), ShownPicture([2_000, 2_000], [100, 100], nil),
        ShownPicture([4_000, 3_000], [2_000, 1_500], nil), ShownPicture([0, 9_000], [10, 10], nil),
        ShownPicture([1, 9_000], [0.1, 900], 2_048), ShownPicture([2_048, 100], [10, 1], nil),
    ])
    func aPictureKeepsTwiceThePixelsItNeeds(picture: ShownPicture) {
        let (pixels, size) = (picture.pixels, picture.size)
        let shown = Picture(frame: Rect(x: 0, y: 0, width: size[0], height: size[1]), asset: "")
        let side = EnoughDetail.longestSide(width: pixels[0], height: pixels[1], shownAs: [shown])
        #expect(side == picture.side)
    }

    @Test func aPictureKeepsEnoughForTheLargestPlaceItIsShownAndForWhatIsCropped() {
        let small = Picture(frame: Rect(x: 0, y: 0, width: 80, height: 60), asset: "")
        let large = Picture(frame: Rect(x: 0, y: 0, width: 1_600, height: 1_200), asset: "")
        // Half of it at 800 points is all of it at 1600.
        let half = Rect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        let cropped = Picture(frame: Rect(x: 0, y: 0, width: 800, height: 600), asset: "", crop: half)
        for pictures in [[small, large], [small, cropped], [cropped]] {
            #expect(EnoughDetail.longestSide(width: 8_000, height: 6_000, shownAs: pictures) == 3_200)
        }
        #expect(EnoughDetail.longestSide(width: 8_000, height: 6_000, shownAs: []) == nil)
    }

    @Test func aCopyIsWorthHavingFromATenthLess() {
        #expect(EnoughDetail.isWorthwhile(90, insteadOf: 100))
        #expect(!EnoughDetail.isWorthwhile(91, insteadOf: 100))
    }

    /// Videos are played and made smaller from a file outside the board.
    @Test(arguments: [false, true])
    func aFileIsHandedOutAsItWasAddedOrNotAtAll(isEncrypted: Bool) async throws {
        let fixture = try StorageFixture()
        let board = try await fixture.board("a")
        await fixture.library.hold(board.id)
        if isEncrypted { _ = try await fixture.library.encrypt(board.id, password: StorageFixture.password) }
        let store = await fixture.library.store(for: board.id)
        let (good, bad) = (fixture.root.appending(path: "good.mov"), fixture.root.appending(path: "bad.mov"))
        try await store.copyAsset(board.assets[0], to: good)
        #expect(try Data(contentsOf: good) == StorageFixture.bytes("a", 100))

        let file = try #require(try await fixture.survey(board.id).storage.files.first)
        try StorageFixture.bytes("x", 100).write(
            to: fixture.library.packageURL(for: board.id).appending(path: file.location), options: .atomic)
        await #expect(throws: (any Error).self) { try await store.copyAsset(board.assets[0], to: bad) }
        #expect(!FileManager.default.fileExists(atPath: bad.path))
        await fixture.library.release(board.id)
    }
}
