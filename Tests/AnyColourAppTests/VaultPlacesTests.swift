#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// Where a board goes, and what stays behind.
    @MainActor
    struct VaultPlacesTests {
        @Test func nothingReadableIsLeftElsewhere() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            let editor = try #require(model.editor)
            editor.select(try #require(editor.board.items.first).id)
            // As earlier versions of the app saved it.
            var styles = InsertStyles()
            styles.sticky = Sticky(frame: Rect(x: 0, y: 0, width: 1, height: 1), text: "salary")
            styles.sticky?.color = .green
            try JSONEncoder().encode(styles).write(to: office.root.appending(path: "styles.json"))
            try await model.encryptForTest(id)
            #expect(try !office.holds("salary", in: office.root))
            #expect(model.savedStyles().sticky?.color == .green, "the look is still remembered")
            model.rememberStyle()
            #expect(try !office.holds("salary", in: office.root))

            let card = try #require(
                editor.board.items.lazy.compactMap { item -> FileCard? in
                    if case .file(let card) = item.content { card } else { nil }
                }.first)
            let preview = try #require(await model.previewURL(for: card))
            #expect(try Data(contentsOf: preview) == Data("figures".utf8) && preview.lastPathComponent == "figures.dat")
            await model.close()
            #expect(!FileManager.default.fileExists(atPath: preview.path))

            // Killed while a preview was open.
            await model.open(id)
            let left = try #require(await model.previewURL(for: card))
            _ = try AppModel(root: office.root)
            #expect(!FileManager.default.fileExists(atPath: left.path))
        }

        @Test func aReadableCopyThatCannotBeDeletedIsOwnedUpTo() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            let folder = office.root.appending(path: "Shared")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            await model.syncing.choose(folder)
            let memory = office.root.appending(path: "Sync")
            func allow(_ mode: Int) throws {
                try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: memory.path)
            }
            let locking = try await office.asking { await model.lock(id) }
            // What sync remembers of the board cannot be deleted.
            try allow(0o555)
            model.syncing.stop()
            await model.vault.submit(vaultPassword)
            await locking.value
            try allow(0o755)
            let words = try #require(model.error)
            #expect(words.hasPrefix(try #require(VaultError.leftover.errorDescription)))
            #expect(words.contains("Sync is off"), "one warning does not hide the other")
            #expect(model.vault.request == nil)
            #expect(model.openInfo?.encrypted == true)
            await model.close()
            _ = try AppModel(root: office.root)
            #expect(try !office.holds("salary", in: memory))
        }

        @Test func nothingOfAClosedBoardStaysInMemory() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            model.inkText.recognize = { _ in "handwritten" }
            model.inkText.recognizePicture = { _ in "photographed" }
            let point = StrokePoint(
                x: 1, y: 2, timeOffset: 0, width: 3, height: 3, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                secondaryScale: 1, threshold: 0)
            let ink = Stroke(
                inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: [point])
            model.editor?.insert(.ink([ink]))
            let frame = Rect(x: 0, y: 0, width: 40, height: 40)
            let shape = Item(content: .shape(Shape(kind: .star, frame: frame)))
            await model.insertFile(try Exporter.png(Board(title: "", items: [shape])))
            await model.flush()
            let items = try #require(model.editor?.board.items)

            // Reads everything there is, as Find and the library's search do.
            func read() async {
                await model.readHandwriting()
                #expect(model.find("handwritten").count == 1 && model.find("photographed").count == 1)
                #expect(items.contains { model.inkText.known($0) != nil })
            }
            func isForgotten() -> Bool {
                model.inkText.boards[id] == nil && model.inkText.drawings.isEmpty && model.thumbnails[id] == nil
                    && items.allSatisfy { model.inkText.known($0) == nil }
            }
            await read()
            model.query = "handwritten"
            await model.refresh()
            await model.inkText.indexing?.value
            #expect(model.inkText.boards[id] != nil)
            model.query = ""
            await model.refresh()
            #expect(await model.thumbnail(for: try #require(model.boards.first)) != nil)

            try await model.encryptForTest(id)
            #expect(isForgotten(), "even what was read before it was locked")
            // Whatever is looked at while it is open goes when it closes.
            await read()
            model.query = "handwritten"
            await model.refresh()
            await model.inkText.indexing?.value
            #expect(model.boards.isEmpty)
            await model.close()
            #expect(isForgotten() && model.images.isEmpty)
        }

        @Test func aReadingThatEndsAfterTheBoardHasClosedIsNotKept() async throws {
            let office = try await Office()
            let (model, id) = (office.model, office.id)
            let frame = Rect(x: 0, y: 0, width: 40, height: 40)
            let shape = Item(content: .shape(Shape(kind: .star, frame: frame)))
            await model.insertFile(try Exporter.png(Board(title: "", items: [shape])))
            let picture = try #require(model.editor?.selectedItems.first)
            try await model.encryptForTest(id)
            let (started, starting) = AsyncStream.makeStream(of: Void.self)
            let (closed, closing) = AsyncStream.makeStream(of: Void.self)
            model.inkText.recognizePicture = { _ in
                starting.finish()
                for await _ in closed {}
                return "photographed"
            }
            let reading = Task { await model.readHandwriting() }
            for await _ in started {}
            await model.close()
            closing.finish()
            await reading.value
            #expect(model.inkText.known(picture) == nil && model.inkText.drawings.isEmpty)
        }

        @Test func aSentCopyOpensOnAnotherDeviceWithThePassword() async throws {
            let (office, other) = (try await Office(), try await Office())
            try await office.model.encryptForTest(office.id)
            let sent = try #require(await office.model.copyForSharing())
            #expect(try !office.holds("salary", in: sent))
            let board = try #require(office.model.editor?.board)
            let model = other.model
            let before = model.boards.count
            let receiving = try await other.asking { await model.importBoard(from: sent) }
            #expect(model.vault.request?.title == "Payroll")
            await model.vault.submit("wrong horse")
            #expect(model.vault.problem != nil)
            await model.vault.submit(vaultPassword)
            await receiving.value
            #expect(model.editor?.board.items == board.items && model.openInfo?.encrypted == true)
            #expect(model.boards.count == before + 1 && model.error == nil)

            // It is this device's own from now on.
            let id = try #require(model.editor?.board.id)
            await model.close()
            await model.open(id)
            #expect(model.editor?.board.id == id)
            await model.close()
            await model.duplicate(id)
            await model.rename(id, to: "Renamed")
            #expect(model.error == nil && Set(model.boards.map(\.title)) == ["Payroll", "Payroll copy", "Renamed"])
            let copy = try #require(model.boards.first { $0.title == "Payroll copy" })
            #expect(copy.encrypted == true)
            await #expect(throws: VaultError.locked) { _ = try await model.library.open(copy.id) }
            await model.open(copy.id)
            #expect(model.editor?.board.items == board.items)

            await model.delete(copy.id)
            #expect(other.keys[copy.id] != nil)
            await model.emptyRecentlyDeleted()
            #expect(other.keys[copy.id] == nil)
        }

        @Test func theKeyOfABoardThatExpiresGoesToo() async throws {
            let office = try await Office()
            try await office.model.encryptForTest(office.id)
            await office.model.close()
            _ = try AppModel(root: office.root, keys: office.keys)
            #expect(office.keys[office.id] != nil)
            let list = office.root.appending(path: "library.json")
            let text = try String(contentsOf: list, encoding: .utf8)
            try Data(text.replacing("\"encrypted\":true", with: "\"encrypted\":true,\"deleted\":0").utf8).write(
                to: list)
            let next = try AppModel(root: office.root, keys: office.keys)
            #expect(await next.library.info(office.id) == nil)
            #expect(office.keys[office.id] == nil)
        }

        @Test func lockingTakesTheBoardOutOfTheSyncFolderAtOnce() async throws {
            let office = try await Office()
            let folder = office.root.appending(path: "Shared")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            await office.model.syncing.choose(folder)
            #expect(try office.holds("figures", in: folder))
            let locking = try await office.asking { await office.model.lock(office.id) }
            // One is asked for at the same time.
            async let syncing: Void = office.model.syncing.syncNow()
            await office.model.vault.submit(vaultPassword)
            await locking.value
            await syncing
            #expect(office.model.syncing.problem == nil && office.model.error == nil)
            #expect(try !office.holds("figures", in: office.root))
            let replicas = try FileManager.default.contentsOfDirectory(atPath: office.root.appending(path: "Sync").path)
            #expect(!replicas.contains { $0.hasSuffix(".board") })

            await office.model.removeLock(office.id)
            await office.model.syncing.syncNow()
            #expect(try office.holds("figures", in: folder))
        }
    }
#endif
