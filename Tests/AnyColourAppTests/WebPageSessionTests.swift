#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import Foundation
    import Testing
    import UniformTypeIdentifiers

    @testable import AnyColourUI

    /// The page is written before anybody sees the sheet, so everything it says can be checked without one.
    @MainActor
    struct WebPageSessionTests {
        private func withBoard(_ body: @MainActor (BoardContext) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            controller.editor.insert(text("Name", 0))
            try await body(
                BoardContext(model: model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
            )
            await model.close()
        }

        private func text(_ words: String, _ x: Double) -> Item.Content {
            .text(TextBox(frame: Rect(x: x, y: 0, width: 100, height: 60), text: words))
        }

        private func written(_ page: WebPageSession) async throws -> String {
            try await eventually("the page is written") { page.file != nil }
            return try String(contentsOf: try #require(page.file).url, encoding: .utf8)
        }

        private func add(_ data: Data, named name: String, to board: BoardContext) async throws {
            let store = await board.model.library.store(for: board.editor.board.id)
            let box = Rect(x: 0, y: 100, width: 200, height: 60)
            let asset = try await store.addAsset(data)
            board.editor.insert(.file(FileCard(frame: box, asset: asset, name: name)))
        }

        @Test func theFileIsSavedOnceItsSizeWasSeenAndGoesAwayOtherwise() async throws {
            try await withBoard { board in
                let page = try #require(await board.model.webPage(of: .board))
                let words = try await written(page)
                #expect(words.contains("Name") && page.size == words.utf8.count)
                #expect(page.warnings.isEmpty && !page.hasClips && page.problem == nil)
                let file = try #require(page.file).url
                #expect(file.lastPathComponent == "Untitled.html")

                (board.panels.webPage, page.ending) = (page, .save)
                board.sheetClosed()
                #expect(board.panels.exporting?.url == file && board.panels.exportType == .html)
                #expect(board.panels.webPage == nil)

                (board.panels.webPage, page.ending) = (page, nil)
                board.sheetClosed()
                try await eventually("nothing is left") {
                    !FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path)
                }
            }
        }

        @Test func soundGoesAlongUnlessThereIsAlotOfIt() async throws {
            try await withBoard { board in
                try await add(Data("a short sound".utf8), named: "Voice note 0:01", to: board)
                try await add(Data("a,b".utf8), named: "table.csv", to: board)
                let small = try #require(await board.model.webPage(of: .board))
                let sound = Data("a short sound".utf8).base64EncodedString()
                #expect(try await written(small).contains(sound))
                #expect(small.hasClips && small.includesClips && small.clipSize == sound.count)
                let size = small.size
                small.includesClips = false
                #expect(small.file == nil, "what was there is out of date")
                #expect(try await !written(small).contains(sound) && small.size < size)

                try await add(Data(count: 16_000_000), named: "film.mov", to: board)
                let large = try #require(await board.model.webPage(of: .board))
                #expect(!large.includesClips && large.clipSize > 20_000_000)
                #expect(try await written(large).utf8.count < 1_000_000)
                // Changing one's mind twice in a row leaves the last word standing.
                large.includesClips = true
                large.includesClips = false
                #expect(try await !written(large).contains(sound))
            }
        }

        @Test func aVeryLargeBoardWarnsAndOffersAPDF() async throws {
            try await withBoard { board in
                let dot = StrokePoint(
                    x: 0, y: 0, timeOffset: 0, width: 3, height: 3, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                    secondaryScale: 1, threshold: 0)
                let stroke = Stroke(
                    inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: [dot])
                board.editor.insert(.ink(Array(repeating: stroke, count: WebPageSession.partLimit)))
                let words = board.editor.insert(text("Only this", 300))
                let page = try #require(await board.model.webPage(of: .board))
                try await eventually("the page is written") { page.file != nil }
                #expect(page.isLarge && page.warnings.contains { $0.contains("PDF") })

                board.editor.selection = [words]
                let part = try #require(await board.model.webPage(of: .selection))
                let content = try await written(part)
                #expect(content.contains("Only this") && !content.contains("Name") && !part.isLarge)
                (board.panels.webPage, part.ending) = (part, .pdf)
                board.sheetClosed()
                try await eventually("the PDF is there instead") { board.panels.exportType == .pdf }
                try await eventually("it can be saved") { board.panels.exporting != nil }
            }
        }

        @Test func aLockedBoardSaysThatThePageIsNot() async throws {
            try await withBoard { board in
                let model = board.model
                model.authenticate = { _ in true }
                try await model.library.setLocked(board.editor.board.id, true)
                await model.refresh()
                let page = try #require(await model.webPage(of: .board))
                #expect(page.warnings.first?.contains("not encrypted") == true)
                _ = try await written(page)
            }
        }

        private func page(of board: BoardContext, answering choice: CoverChoice?) async throws -> WebPageSession? {
            let asking = Task { await board.model.webPage(of: .board) }
            try await eventually("it asks") { board.model.coverQuestion.isAsking }
            board.model.coverQuestion.reply(choice)
            return await asking.value
        }

        @Test func coversAreAskedAboutBeforeAnythingIsWritten() async throws {
            try await withBoard { board in
                board.editor.insert(text("Paris", 500))
                board.editor.coverSelection()
                let refused = try await page(of: board, answering: nil)
                #expect(refused == nil && board.model.error == nil)
                let covered = try #require(try await page(of: board, answering: .covered))
                #expect(try await !written(covered).contains("Paris"))
                let revealed = try #require(try await page(of: board, answering: .revealed))
                #expect(try await written(revealed).contains("Paris"))
            }
        }

        @Test func whatCannotBeMadeSaysWhy() async throws {
            try await withBoard { board in
                board.editor.selection = []
                #expect(await board.model.webPage(of: .selection) == nil)
                #expect(board.model.error == "Select something first.")
                board.model.error = nil
                board.editor.insert(text("Mars", 4e9))
                let page = try #require(await board.model.webPage(of: .board))
                try await eventually("it gives up") { page.problem != nil }
                #expect(page.problem?.contains("too far apart") == true && page.file == nil)

                board.editor.selectAll()
                board.editor.delete()
                #expect(await board.model.webPage(of: .board) == nil && board.model.error == "Nothing to export.")
            }
        }
    }
#endif
