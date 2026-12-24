#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import CoreGraphics
    import Foundation
    import ImageIO
    import Synchronization
    import Testing
    import UniformTypeIdentifiers

    @testable import AnyColourUI

    /// An app with one open board that holds a photograph far larger than it is shown.
    @MainActor
    private final class Gallery {
        let root = temporaryRoot()
        let model: AppModel
        let id: UUID
        var storage: StorageSession { model.storage }
        var editor: Editor { get throws { try #require(model.editor) } }

        init() async throws {
            model = try AppModel(root: root)
            model.storage.isShown = true
            await model.newBoard()
            id = try #require(model.editor?.board.id)
            model.editor?.rename("Holiday")
            await model.insertFile(try Self.photo())
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 80, height: 80), text: "Beach")))
            await model.flush()
            try #require(model.editor?.board.items.count == 2)
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        /// Noise, as grain is what makes photographs large.
        static func photo() throws -> Data {
            let (width, height) = (3_200, 2_400)
            let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try #require(
                CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            arc4random_buf(context.data, context.bytesPerRow * height)
            let data = NSMutableData()
            let destination = try #require(
                CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
            try #require(CGImageDestinationFinalize(destination))
            return data as Data
        }

        var asset: String {
            get throws { try #require(editor.board.assets.first) }
        }

        func size() async -> Int { await model.library.storage().boards[id] ?? 0 }

        /// Works out what can be saved, and takes it all.
        func plan() async throws -> SmallerPlan {
            await storage.prepare(id)
            return try #require(storage.plan, "\(storage.problem ?? "")")
        }
    }

    @MainActor @Suite(.serialized)
    struct StorageAppTests {
        @Test func theOpenBoardIsSmallerAfterwardsAndGoesOnFromThere() async throws {
            let shop = try await Gallery()
            let (before, size) = (try shop.editor.board, await shop.size())
            let plan = try await shop.plan()
            #expect(plan.pictures.count == 1 && plan.saving > 0 && plan.saving == plan.saving(by: \.shrinksPictures))

            await shop.storage.makeSmaller()
            #expect(shop.storage.result?.contains("was freed") == true, "\(shop.storage.result ?? "")")
            #expect(await size - shop.size() >= plan.saving)
            let after = try shop.editor.board
            #expect(after.items.map(\.id) == before.items.map(\.id))
            #expect(after.items.map(\.frame) == before.items.map(\.frame))
            #expect(Set(after.assets).isDisjoint(with: before.assets))
            #expect(after.assets.allSatisfy(shop.model.images.contains), "both are there to be drawn")
            #expect(try shop.model.images[shop.asset]?.width == 2_048)

            #expect(try !shop.editor.canUndo, "undo would bring back a picture whose file is gone")
            try shop.editor.rename("Holiday 2")
            await shop.model.close()
            await shop.model.open(shop.id)
            #expect(try shop.editor.title == "Holiday 2" && shop.editor.board.assets == after.assets)
            #expect(try await shop.plan().isHopeless, "there is nothing left to do")
        }

        /// Uses the hardware encoder, which has taken a Mac down with it: `ANYCOLOUR_FILMS=1 make test` to include it.
        @Test(.enabled(if: ProcessInfo.processInfo.environment["ANYCOLOUR_FILMS"] != nil))
        func aLargeVideoBecomes1080p() async throws {
            let shop = try await Gallery()
            let video = try await noisyMovie(width: 2_560, height: 1_440)
            await shop.model.insertVideo(video, named: "Waves.mov")
            await shop.model.flush()
            let size = await shop.size()
            let plan = try await shop.plan()
            #expect(plan.pictures.count == 1 && plan.videos.count == 1)
            #expect(plan.saving(by: \.shrinksPictures) > 0 && plan.saving(by: \.shrinksVideos) > 0)
            #expect(plan.saving == plan.saving(by: \.shrinksPictures) + plan.saving(by: \.shrinksVideos))
            await shop.storage.makeSmaller()
            #expect(await size - shop.size() >= plan.saving)
            let film = try await shop.model.library.store(for: shop.id).asset(shop.editor.board.assets[1])
            let poster = await MediaFiles.poster(of: film, named: "Waves.mov", in: shop.model.scratch)
            #expect(poster?.width == 960 && poster?.height == 540)
        }

        @Test func aVersionThatStillHasTheLargePictureHasToGoToo() async throws {
            let shop = try await Gallery()
            await shop.model.saveVersion(named: "Before exam")
            var plan = try await shop.plan()
            #expect(plan.saving == 0 && plan.holders > 0 && plan.canRemoveNew)
            #expect(plan.oldVersions.isEmpty)
            let size = await shop.size()
            shop.storage.plan = plan
            await shop.storage.makeSmaller()
            #expect(shop.storage.result == nil, "nothing would come of it, so nothing is done")
            #expect(await shop.size() == size)

            plan.removesNew = true
            #expect(plan.removesOld && plan.holders == 0)
            #expect(plan.saving > 0 && plan.saving(by: \.removesNew) == plan.saving)
            #expect(SmallerChoices.list(plan.allVersions).contains("among them “Before exam”"))
            shop.storage.plan = plan
            await shop.storage.makeSmaller()
            #expect(await size - shop.size() >= plan.saving)
            #expect(await shop.model.versions().allSatisfy { $0.label != "Before exam" })
            plan.removesOld = false
            #expect(!plan.removesNew)
        }

        @Test func versionsAreOldAfterThirtyDays() async throws {
            let shop = try await Gallery()
            await shop.model.saveVersion(named: "")
            shop.storage.now = { Date(timeIntervalSinceNow: 31 * 24 * 60 * 60) }
            var plan = try await shop.plan()
            #expect(!plan.oldVersions.isEmpty && !plan.canRemoveNew && plan.saving == 0)
            plan.removesOld = true
            shop.storage.plan = plan
            await shop.storage.makeSmaller()
            #expect(try shop.model.images[shop.asset]?.width == 2_048)
            #expect(await shop.model.versions().isEmpty)
        }

        @Test func aLockedBoardShowsOnlyItsSizeUntilItIsOpen() async throws {
            let shop = try await Gallery()
            let keys = try await shop.model.encryptForTest(shop.id)
            await shop.storage.refresh()
            await shop.storage.look(into: shop.id)
            #expect(try #require(shop.storage.boards[shop.id]?.parts[.pictures]) > 1 << 20)
            _ = try await shop.plan()
            await shop.model.close()
            #expect(shop.storage.boards.isEmpty && shop.storage.plan == nil, "closing it forgets what is in it")
            await shop.storage.look(into: shop.id)
            let row = try #require(shop.storage.rows.first)
            #expect(shop.storage.isHidden(row.info) && row.bytes > 1 << 20)
            #expect(shop.storage.boards.isEmpty)

            await shop.model.open(shop.id)
            let asked = keys.asked
            _ = try await shop.plan()
            await shop.storage.makeSmaller()
            #expect(shop.model.isOpen(shop.id) && keys.asked == asked, "it opens again without asking")
            #expect(try shop.model.images[shop.asset]?.width == 2_048)
            #expect(await shop.model.library.info(shop.id)?.encrypted == true)
        }

        @Test func aLockedBoardStaysShutWhenTheAppIsLeftMeanwhile() async throws {
            let shop = try await Gallery()
            try await shop.model.encryptForTest(shop.id)
            _ = try await shop.plan()
            let work = Task { await shop.storage.makeSmaller() }
            try await eventually("the board is closed") { shop.model.openID == nil }
            await shop.model.closeIfLocked()
            await work.value
            #expect(shop.model.openID == nil)
            #expect(await shop.model.library.key(of: shop.id) == nil)
        }

        @Test func cancellingLeavesTheBoardAsItIs() async throws {
            let shop = try await Gallery()
            let (board, size) = (try shop.editor.board, await shop.size())
            _ = try await shop.plan()
            // Asked just before the first file is made.
            shop.storage.freeSpace = {
                withUnsafeCurrentTask { $0?.cancel() }
                return nil
            }
            // In a task of its own, as a test that cancels itself counts for nothing.
            await Task { await shop.storage.makeSmaller() }.value
            #expect(shop.storage.result == "Nothing was changed.")
            #expect(try shop.editor.board == board)
            #expect(await shop.size() == size)
            #expect(!shop.storage.work.isRunning)
        }

        @Test func aNearlyFullDeviceIsSaidSoAndNothingChanges() async throws {
            let shop = try await Gallery()
            let board = try shop.editor.board
            _ = try await shop.plan()
            shop.storage.freeSpace = { 1 << 20 }
            shop.storage.isShown = false
            await shop.storage.makeSmaller()
            let notice = try #require(shop.storage.work.notice, "said over the window, as the sheet has gone")
            #expect(notice.message.contains("not enough free space") && notice.message.contains("as it was"))
            #expect(try shop.editor.board == board)
        }

        @Test func aBoardSharedLiveIsLeftAlone() async throws {
            let shop = try await Gallery()
            _ = try await shop.plan()
            let session = try #require(await shop.model.hostSession())
            await shop.storage.makeSmaller()
            #expect(shop.storage.result?.contains("Stop sharing") == true)
            #expect(session.phase == .hosting && shop.model.isOpen(shop.id))
            await shop.storage.prepare(shop.id)
            #expect(shop.storage.plan == nil && shop.storage.problem?.contains("Stop sharing") == true)
            await shop.model.close()
        }

        @Test func aClosedBoardStaysClosed() async throws {
            let shop = try await Gallery()
            await shop.model.close()
            let plan = try await shop.plan()
            let size = await shop.size()
            await shop.storage.makeSmaller()
            #expect(await size - shop.size() >= plan.saving && plan.saving > 0)
            #expect(shop.model.openID == nil)
        }

        @Test func deletedBoardsHaveALineOfTheirOwnAndCanGo() async throws {
            let shop = try await Gallery()
            await shop.model.delete(shop.id)
            await shop.storage.refresh()
            #expect(shop.storage.rows.isEmpty && shop.storage.deleted.map(\.id) == [shop.id])
            await shop.storage.emptyRecentlyDeleted()
            #expect(shop.storage.deleted.isEmpty && shop.storage.found?.boards.isEmpty == true)
        }

        @Test func theLargestItemsHaveAPictureAndAreFoundOnTheBoard() async throws {
            let shop = try await Gallery()
            await shop.model.insertVideo(try await redMovie(width: 320, height: 180), named: "Red.mov")
            await shop.model.attachFile(try await pdfData(try shop.editor.board, images: [:]), named: "Plan.pdf")
            await shop.model.attachFile(Data("words".utf8), named: "notes.txt")
            await shop.model.close()
            await shop.storage.refresh()
            await shop.storage.look(into: shop.id)
            let files = try #require(shop.storage.boards[shop.id]?.files)
            #expect(files.first?.part == .pictures)
            for file in files {
                let picture = await shop.storage.picture(of: file, on: shop.id)
                #expect((picture == nil) == (file.part == .files), "\(file.part)")
                #expect(max(picture?.width ?? 0, picture?.height ?? 0) <= 960)
            }
            await shop.storage.showOnBoard(try #require(files.first), board: shop.id)
            #expect(try shop.editor.selection == [files[0].items[0].id] && !shop.storage.isShown)
            let centre = try #require(shop.model.visibleRect?.center)
            #expect(centre.distance(to: files[0].items[0].frame.center) < 1)
        }

        @Test func filesAreKnownByTheirNames() {
            let names: [String: StoragePart] = [
                "Film.MOV": .video, "song.mp3": .sound, "Voice note 0:12": .sound, "paper.pdf": .pdfs,
                "table.csv": .files, "": .files,
            ]
            for (name, part) in names { #expect(StorageSession.part(ofFile: name) == part, "\(name)") }
        }

        @Test func aVideoThatIsSmallEnoughOrOfAnotherKindIsLeftAlone() async throws {
            let shop = try await Gallery()
            await shop.model.insertVideo(try await noisyMovie(width: 1_280, height: 720), named: "Small.mov")
            await shop.model.insertVideo(try await redMovie(width: 3_840, height: 2_160), named: "Plain.mov")
            #expect(try await shop.plan().videos.isEmpty)
            #expect(SmallerVideo.fileName(for: ["a.mov", "b.mp4"]) == nil)
            #expect(SmallerVideo.fileName(for: ["a.MOV", "b.mov"]) == "video.mov")
            #expect(SmallerVideo.fileName(for: ["a.avi"]) == nil)
        }
    }
#endif
