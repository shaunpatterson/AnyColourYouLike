#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct AppModelTests {
        @Test func libraryOrganisesDeletesAndRestoresBoards() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)

            await model.newBoard()
            let id = try #require(model.editor?.board.id)
            await model.rename(id, to: "Roadmap")
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "pelican")))
            await model.flush()

            await model.createFolder(named: "Work")
            await model.move(id, to: try #require(model.folders.first).id)
            await model.setFavorite(id, true)
            await model.duplicate(id)
            #expect(Set(model.boards.map(\.title)) == ["Roadmap", "Roadmap copy"])

            model.query = "pelican"
            await model.refresh()
            #expect(model.boards.count == 2, "text on boards is searchable")
            model.query = ""

            await model.delete(id)
            #expect(model.boards.map(\.title) == ["Roadmap copy"])
            model.filter = .recentlyDeleted
            await model.refresh()
            #expect(model.boards.map(\.title) == ["Roadmap"])
            await model.restore(id)
            model.filter = .favorites
            await model.refresh()
            #expect(model.boards.map(\.title) == ["Roadmap"])
            #expect(model.error == nil)
        }

        @Test func insertingFoldersAndErrorsBehave() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            #expect(await model.export(.pdf, selectionOnly: false) == nil && model.visibleRect == nil)
            await model.newBoard()
            #expect(await model.export(.png, selectionOnly: false) == nil)
            #expect(model.error == "Nothing to export.")
            model.error = nil

            model.insertTable()
            model.insertLink("example.com/page")
            #expect(model.editor?.board.items.map(\.text) == ["", "example.com https://example.com/page"])
            model.insertLink("http://")
            #expect(model.error == "That is not a web address.")
            model.error = nil
            await model.insertFile(Data("not a picture".utf8))
            #expect(model.error == "That file is not an image or PDF.")

            let before = model.controller?.viewport.zoom ?? 0
            model.zoom(by: 2)
            #expect(model.controller?.viewport.zoom == before * 2)
            model.zoomToFit()
            let shown = try #require(model.visibleRect)
            #expect(model.editor?.board.items.allSatisfy { shown.contains($0.frame.center) } == true)

            // Pictures, settings and order survive closing and reopening.
            await model.insertFile(try await exported(model, .png, selectionOnly: false))
            let board = try #require(model.editor?.board)
            await model.close()
            model.sort = .title
            await model.open(board.id)
            #expect(model.editor?.board == board && model.images.count == 1)

            await model.createFolder(named: "A")
            let folder = try #require(model.folders.first)
            await model.renameFolder(folder.id, to: "B")
            model.filter = .folder(folder.id)
            await model.createFolder(named: "inner")
            await model.newBoard()
            await model.refresh()
            #expect(model.boards.count == 1 && model.folders.contains { $0.parent == folder.id && $0.name == "inner" })
            await model.deleteFolder(folder.id)
            #expect(model.filter == .all)

            let id = try #require(model.editor?.board.id)
            await model.delete(id)
            #expect(model.editor == nil)
            await model.deletePermanently(id)
            model.filter = .recentlyDeleted
            await model.refresh()
            #expect(model.boards.isEmpty)
            await model.rename(board.id, to: "Closed rename")
            model.filter = .all
            await model.refresh()
            #expect(model.boards.map(\.title) == ["Closed rename"])
        }
    }
#endif
