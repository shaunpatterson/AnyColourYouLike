#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import PDFKit
    import Testing

    @testable import AnyColourUI

    /// A PDF with these words on its pages, one page each.
    @MainActor
    private func document(_ words: [String]) async throws -> Data {
        var board = Board(title: "d")
        for (i, word) in words.enumerated() {
            let frame = Rect(x: 0, y: Double(i) * 1_000, width: 200, height: 260)
            board.items.append(Item(content: .text(TextBox(frame: frame, text: word))))
            board.scenes.append(BoardScene(name: word, rect: frame))
        }
        return try await pdfData(board, images: [:])
    }

    private func locked(_ data: Data) throws -> Data {
        let opened = try #require(PDFDocument(data: data))
        return try #require(
            opened.dataRepresentation(options: [
                PDFDocumentWriteOption.userPasswordOption: "open", PDFDocumentWriteOption.ownerPasswordOption: "own",
            ]))
    }

    @MainActor
    private struct Fixture {
        let root = temporaryRoot()
        let model: AppModel
        let editor: Editor

        init() async throws {
            model = try AppModel(root: root)
            await model.newBoard()
            editor = try #require(model.editor)
        }

        var pictures: [AnyColourCore.Picture] {
            editor.board.items.compactMap { if case .picture(let shown) = $0.content { shown } else { nil } }
        }

        /// Imports a file and says yes to all of its pages.
        func importAll(_ data: Data) async throws {
            await model.insertFile(data)
            let asked = try #require(model.pdfs.waiting.first)
            await model.add(try #require(PageChoice.all.pages(of: asked.file.pageCount)), .column, of: asked)
        }

        func finish() async {
            await model.close()
            try? FileManager.default.removeItem(at: root)
        }
    }

    @MainActor
    @Suite
    struct PDFImportTests {
        @Test
        func theChosenPagesArriveTogetherFromOneFile() async throws {
            let app = try await Fixture()
            await app.model.insertFile(try await document(["one", "two", "three"]))
            #expect(app.pictures.isEmpty && !app.editor.canUndo, "nothing until the pages are chosen")
            let asked = try #require(app.model.pdfs.waiting.first)
            #expect(asked.file.pageCount == 3)
            await app.model.add([1, 3], .grid, of: asked)
            #expect(app.pictures.map(\.page) == [1, 3])
            #expect(Set(app.pictures.map(\.asset)).count == 1 && app.model.images.count == 1)
            #expect(app.editor.selection.count == 2 && app.model.pdfs.waiting.isEmpty)
            app.editor.undo()
            #expect(app.pictures.isEmpty && !app.editor.canUndo)
            app.editor.redo()

            let id = app.editor.board.id
            let before = app.editor.board
            await app.model.close()
            await app.model.open(id)
            #expect(app.model.editor?.board == before)
            #expect(app.model.images.pdf(try #require(app.pictures.first).asset)?.pageCount == 3)
            await app.finish()
        }

        @Test
        func decliningAddsNothingAndClosingTheBoardForgetsTheQuestion() async throws {
            let app = try await Fixture()
            let data = try await document(["one", "two"])
            await app.model.place([.pdf(data), .text("note"), .pdf(data)], at: nil)
            #expect(app.editor.board.items.count == 1, "the note need not wait")
            #expect(app.model.pdfs.waiting.count == 2)
            app.model.cancel(try #require(app.model.pdfs.waiting.first))
            #expect(app.model.pdfs.waiting.count == 1)
            await app.model.close()
            #expect(app.model.pdfs.waiting.isEmpty && app.model.error == nil)
            await app.finish()
        }

        @Test
        func filesThatCannotBeShownSayWhy() async throws {
            let app = try await Fixture()
            let good = try await document(["one"])
            await app.model.insertFile(try locked(good))
            #expect(app.model.error?.contains("password") == true)
            await app.model.insertFile(good.prefix(60))
            #expect(app.model.error?.contains("damaged") == true)
            await app.model.insertFile(good + Data(count: PDFFile.byteLimit))
            #expect(app.model.error?.contains("too large") == true)
            #expect(app.editor.board.items.isEmpty)
            // Attached or dropped, it is not lost: the file is there to open elsewhere.
            await app.model.attachFile(try locked(good), named: "private.pdf")
            await app.model.place([.file(try locked(good), name: "again.pdf")], at: nil)
            #expect(app.editor.board.items.map(\.text) == ["private.pdf", "again.pdf"])
            #expect(app.model.error?.contains("added as a file") == true)
            await app.finish()
        }

        @Test
        func aFileTooLargeToHoldIsNotRead() async throws {
            let app = try await Fixture()
            let url = URL.temporaryDirectory.appending(path: "huge-\(UUID().uuidString).pdf")
            defer { try? FileManager.default.removeItem(at: url) }
            try await document(["one"]).write(to: url)
            let handle = try FileHandle(forWritingTo: url)
            // All holes, so it takes no room.
            try handle.truncate(atOffset: UInt64(Incoming.byteLimit) + 1)
            try handle.close()
            #expect(app.model.mediaFile(at: url) == nil && app.model.error?.contains("100 MB") == true)
            await app.finish()
        }

        // MARK: Words

        @Test
        func wordsInPagesAreFoundOnTheBoardAndInTheLibrary() async throws {
            let app = try await Fixture()
            try await app.importAll(try await document(["Quarterly figures", "Annual summary"]))
            await app.model.readHandwriting()
            #expect(app.model.find("annual SUMMARY").map(\.id) == [app.editor.board.items[1].id])
            #expect(app.model.find("missing").isEmpty)
            app.editor.crop(app.editor.board.items[0].id, to: Rect(x: 0, y: 0.5, width: 1, height: 0.5))
            await app.model.readHandwriting()
            #expect(app.model.find("quarterly").isEmpty, "those words are cropped away")
            app.editor.undo()
            app.editor.selection = [app.editor.board.items[1].id]
            app.editor.delete()
            await app.model.readHandwriting()
            #expect(app.model.find("annual").isEmpty, "only pages on the board count")

            let id = app.editor.board.id
            await app.model.close()
            _ = await app.model.searchBoards("quarterly")
            await app.model.inkText.indexing?.value
            #expect(await app.model.searchBoards("quarterly").map(\.id) == [id])
            #expect(await app.model.searchBoards("annual").isEmpty)
            await app.finish()
        }

        @Test
        func textIsCopiedExactlyFromThePartThatShows() async throws {
            let app = try await Fixture()
            await app.model.insertFile(try await document(["Exact words"]))
            let page = try #require(app.editor.board.items.first)
            app.model.inkText.recognizePicture = { _ in "a guess" }
            app.editor.selection = [page.id]
            await app.model.addTextFromPicture()
            #expect(app.editor.board.items.last?.text == "Exact words")
            await app.finish()
        }

        /// A PDF that holds only a picture of its page, as a scanner makes.
        private func scan(_ text: String) async throws -> Data {
            let sheet = Rect(x: 0, y: 0, width: 400, height: 300)
            let words = TextBox(
                frame: Rect(x: 20, y: 40, width: 360, height: 100), text: text, style: TextStyle(size: 48, bold: true))
            let png = try Exporter.png(Board(title: "", items: [Item(content: .text(words))]), rect: sheet)
            var pictures = Artwork()
            pictures.add(png, as: "scan")
            let page = Board(title: "", items: [Item(content: .picture(Picture(frame: sheet, asset: "scan")))])
            return try await pdfData(page, images: pictures)
        }

        @Test
        func scannedPagesAreReadLikePictures() async throws {
            let app = try await Fixture()
            var readings = 0
            app.model.inkText.recognizePicture = { image in
                readings += 1
                return try await Handwriting.recognize(image: image)
            }
            await app.model.insertFile(try await scan("PLATFORM NINE"))
            let id = try #require(app.editor.board.items.first?.id)
            await app.model.readHandwriting()
            #expect(app.model.find("platform nine").map(\.id) == [id])
            app.editor.selection = [id]
            await app.model.addTextFromPicture()
            #expect(app.editor.board.items.last?.text == "PLATFORM\nNINE" && readings == 1)
            app.editor.undo()

            let board = app.editor.board.id
            await app.model.close()
            _ = await app.model.searchBoards("platform")
            await app.model.inkText.indexing?.value
            #expect(await app.model.searchBoards("platform").map(\.id) == [board] && readings == 1)
            await app.finish()
        }

        @Test
        func nothingALockedPDFSaysIsRememberedOnceItIsClosed() async throws {
            let app = try await Fixture()
            await app.model.insertFile(try await document(["salaries"]))
            let page = try #require(app.editor.board.items.first)
            try await app.model.encryptForTest(app.editor.board.id)
            await app.model.readHandwriting()
            #expect(app.model.find("salaries").count == 1)
            await app.model.close()
            #expect(app.model.inkText.known(page) == nil && app.model.images.isEmpty)
            await app.finish()
        }

        // MARK: Changing and exporting

        @Test
        func turningKeepsThePageAndOtherAdjustmentsMakeItAnImage() async throws {
            let app = try await Fixture()
            await app.model.insertFile(try await document(["words"]))
            let id = try #require(app.editor.board.items.first?.id)
            let original = try #require(app.pictures.first)
            await app.model.apply(.rotate, to: id)
            #expect(app.pictures == [original] && app.editor.item(id)?.rotation == .pi / 2)
            await app.model.apply(.invert, to: id)
            let inverted = try #require(app.pictures.first)
            #expect(inverted.page == nil && inverted.frame == original.frame)
            #expect((app.model.images[inverted.asset]?.width ?? 0) > 2_000)
            app.editor.undo()
            #expect(app.pictures == [original])
            await app.finish()
        }

        @Test
        func theAnnotatedCopyHoldsTheChosenPages() async throws {
            let app = try await Fixture()
            #expect(await app.model.export(.pdf, of: .pages) == nil && app.model.error != nil)
            app.model.error = nil
            try await app.importAll(try await document(["one", "two"]))
            let all = try #require(PDFDocument(data: try await exported(app.model, .pdf, of: .pages)))
            #expect(all.pageCount == 2 && all.findString("two", withOptions: []).count == 1)
            app.editor.selection = [app.editor.board.items[1].id]
            let one = try #require(PDFDocument(data: try await exported(app.model, .pdf, of: .selectedPages)))
            #expect(one.pageCount == 1 && one.string?.contains("two") == true)
            #expect(app.model.error == nil)
            await app.finish()
        }

        @Test
        func theQuestionIsAskedOnScreenAndAnswered() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let harness = try Harness(root: root)
            await harness.model.newBoard()
            _ = try await harness.canvas()
            // SwiftUI describes its controls only once assistive technology has asked for them.
            NSApplication.shared.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: kCFBooleanTrue,
                with: "AXEnhancedUserInterface")
            await harness.model.insertFile(try await document(["one", "two"]))
            func find(_ name: String, under control: Control) -> Control? {
                control.names.contains(name)
                    ? control : control.children.lazy.compactMap { find(name, under: $0) }.first
            }
            func add() -> Control? { harness.window.attachedSheet.flatMap { find("pdfAdd", under: Control(node: $0)) } }
            try await harness.until("the pages are asked about") { add() != nil }
            try #require(add()).press()
            let editor = try #require(harness.model.editor)
            try await harness.until("both pages are on the board") { editor.board.items.count == 2 }
            try await harness.until("the sheet has gone") { harness.window.attachedSheet == nil }
            await harness.close()
        }
    }
#endif
