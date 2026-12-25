#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import PencilKit
    import Testing
    import UniformTypeIdentifiers

    @testable import AnyColourUI

    /// Stands in for the system pasteboard, so tests never touch the user's.
    @MainActor
    final class FakePasteboard: SystemPasteboard {
        var holdsBoardItems = false
        var things: [Incoming] = []
        var png: Data?

        func contents() -> [Incoming] { things }

        var mayHoldWords: Bool { words() != nil }

        func words() -> String? {
            let words = things.compactMap { if case .text(let text) = $0 { text } else { nil } }
            return words.isEmpty ? nil : words.joined(separator: "\n")
        }

        func claimForBoardItems(text: String) {
            holdsBoardItems = true
            things = text.isEmpty ? [] : [.text(text)]
        }

        func write(png: Data) {
            self.png = png
            holdsBoardItems = false
            things = [.image(png)]
        }

        func write(text: String) {
            holdsBoardItems = false
            things = [.text(text)]
        }

        /// Another app copies something.
        func copiedElsewhere(_ things: [Incoming]) {
            holdsBoardItems = false
            self.things = things
        }
    }

    /// A model with a new, empty board open.
    @MainActor
    func openBoard(_ root: URL) async throws -> (AppModel, Editor) {
        let model = try AppModel(root: root)
        await model.newBoard()
        return (model, try #require(model.editor))
    }

    @MainActor
    func picture() throws -> Data {
        // Forty by twenty pixels: two to the point.
        let area = Rect(x: 0, y: 0, width: 20, height: 10)
        return try Exporter.png(Board(title: "p"), rect: area)
    }

    @MainActor
    func document(pages: Int) async throws -> Data {
        var board = Board(title: "d")
        board.scenes = (0..<pages).map { BoardScene(name: "\($0)", rect: Rect(x: 0, y: 0, width: 100, height: 80)) }
        return try await pdfData(board, images: [:])
    }

    private let sticky = Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "mine")

    @MainActor
    struct PasteTests {
        @Test func eachKindOfContentBecomesItsOwnKindOfItem() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            let pasteboard = FakePasteboard()
            func paste(_ thing: Incoming) async -> [Item] {
                let before = editor.board.items.count
                pasteboard.copiedElsewhere([thing])
                await model.paste(from: pasteboard)
                let new = Array(editor.board.items.dropFirst(before))
                #expect(editor.selection == Set(new.map(\.id)))
                return new
            }

            guard case .sticky(let note) = try #require(await paste(.text("milk, eggs")).first).content else {
                Issue.record("short text is a sticky note")
                return
            }
            #expect(note.text == "milk, eggs")
            let centre = try #require(model.visibleRect?.center)
            #expect(note.frame.center == centre, "pasted things arrive where the user is looking")

            let essay = String(repeating: "a long sentence about nothing much. ", count: 40)
            guard case .text(let box) = try #require(await paste(.text(essay)).first).content else {
                Issue.record("long text is a text box")
                return
            }
            #expect(box.text == essay && box.frame.height > 200)

            let address = try #require(URL(string: "https://example.org/a/b"))
            guard case .link(let card) = try #require(await paste(.link(address)).first).content else {
                Issue.record("an address is a link card")
                return
            }
            #expect(card.url == "https://example.org/a/b" && card.title == "example.org")

            let shown = try #require(await paste(.image(try picture())).first)
            guard case .picture(let photo) = shown.content else {
                Issue.record("an image is a picture")
                return
            }
            #expect(photo.frame.width == 40 && photo.frame.height == 20 && model.images[photo.asset] != nil)
            let attached = try #require(await paste(.file(Data("a,b".utf8), name: "t.csv")).first)
            guard case .file(let file) = attached.content else {
                Issue.record("any other file is a file card")
                return
            }
            #expect(file.name == "t.csv")
            guard case .file = try #require(await paste(.image(Data("<svg/>".utf8))).first).content else {
                Issue.record("a picture that cannot be read is kept as a file")
                return
            }
            #expect(model.error == nil)
        }

        @Test func aPastedPDFIsAPictureOfItsPage() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            await model.place([.pdf(try document(pages: 1))], at: Point(x: 70, y: 90))
            guard case .picture(let page) = editor.board.items.first?.content else {
                Issue.record("a PDF is a picture")
                return
            }
            #expect(page.page == 1 && page.frame.width == 200 && page.frame.center == Point(x: 70, y: 90))
        }

        @Test func severalThingsSitSideBySideAndUndoTogether() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            await model.place(
                [.text("one"), .file(try picture(), name: "photo.png"), .text("three")], at: Point(x: 500, y: 300))
            let frames = editor.board.items.map(\.frame)
            #expect(frames.count == 3)
            #expect(frames[0].center == Point(x: 500, y: 300))
            #expect(frames[1].minX > frames[0].maxX && frames[2].minX > frames[1].maxX)
            guard case .picture = editor.board.items[1].content else {
                Issue.record("a dropped image file is shown as a picture")
                return
            }
            editor.undo()
            #expect(editor.board.items.isEmpty)
            await model.place([], at: nil)
            #expect(model.error != nil && editor.board.items.isEmpty)
        }

        @Test func whicheverWasCopiedLastIsPasted() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            let pasteboard = FakePasteboard()
            editor.insert(.sticky(sticky))

            pasteboard.copiedElsewhere([.text("older")])
            model.copy(to: pasteboard)
            await model.paste(from: pasteboard)
            #expect(editor.board.items.map(\.text) == ["mine", "mine"])

            pasteboard.copiedElsewhere([.text("newer")])
            await model.paste(from: pasteboard)
            #expect(editor.board.items.map(\.text) == ["mine", "mine", "newer"])

            model.cut(to: pasteboard)
            #expect(editor.board.items.count == 2)
            await model.paste(from: pasteboard)
            #expect(editor.board.items.map(\.text) == ["mine", "mine", "newer"])

            pasteboard.copiedElsewhere([])
            await model.paste(from: pasteboard)
            #expect(editor.board.items.count == 4, "an empty pasteboard leaves the board's own clipboard")

            // Copying nothing leaves the other app's words where they were.
            editor.selection = []
            pasteboard.copiedElsewhere([.text("kept")])
            model.copy(to: pasteboard)
            #expect(pasteboard.things == [.text("kept")])

            // On another board, items copied here arrive as their words.
            editor.selectAll()
            model.copy(to: pasteboard)
            await model.newBoard()
            await model.paste(from: pasteboard)
            #expect(model.editor?.board.items.count == 1)
            #expect(model.editor?.board.items.first?.text.contains("mine") == true)
        }

        @Test func copyAsImageAndSelectionExportHoldOnlyTheSelection() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            let pasteboard = FakePasteboard()
            await model.copyAsImage(to: pasteboard)
            #expect(pasteboard.png == nil && model.error == "Select something first.")
            #expect(await model.export(.pdf, of: .selection) == nil)
            model.error = nil

            let wanted = editor.insert(.sticky(sticky))
            editor.insert(.sticky(Sticky(frame: Rect(x: 2_000, y: 900, width: 100, height: 100))))
            editor.addScene(named: "All", rect: Rect(x: 0, y: 0, width: 2_100, height: 1_000))
            editor.selection = [wanted]

            await model.copyAsImage(to: pasteboard)
            let image = try #require(pasteboard.png.flatMap(Exporter.decode))
            // The note and its margin, at two pixels to the point.
            #expect(image.width == 296 && image.height == 296)

            let pdf = try await exported(model, .pdf, of: .selection)
            let parsed = try #require(CGDataProvider(data: pdf as CFData).flatMap(CGPDFDocument.init))
            #expect(parsed.numberOfPages == 1, "the board's scenes do not apply to a selection")
            #expect(parsed.page(at: 1)?.getBoxRect(.mediaBox).size == CGSize(width: 148, height: 148))
            #expect(editor.board.items.count == 2 && model.error == nil)
        }

        @Test func wordsAndAddressesAreToldApart() {
            func read(_ text: String) -> Incoming? { .of(ink: nil, image: nil, pdf: nil, url: nil, text: text) }
            #expect(read("  https://example.org/x \n") == URL(string: "https://example.org/x").map(Incoming.link))
            for words in ["javascript:alert(1)", "file:///etc/passwd", "see https://example.org", "http://"] {
                #expect(read(words) == .text(words))
            }
            #expect(read(" \n ") == nil)
            #expect(read(String(repeating: "x", count: 20_000)) == .text(String(repeating: "x", count: 10_000)))
            let image = Data([1])
            let web = URL(string: "https://example.org/cat.png")
            #expect(Incoming.of(ink: nil, image: image, pdf: nil, url: web, text: web?.absoluteString) == .image(image))
            #expect(Incoming.of(ink: nil, image: image, pdf: nil, url: nil, text: "a cell") == .text("a cell"))
            #expect(Incoming.of(ink: nil, image: nil, pdf: image, url: nil, text: nil) == .pdf(image))
            #expect(Incoming.of(ink: nil, image: nil, pdf: nil, url: web, text: "A cat") == web.map(Incoming.link))
        }

        /// Notes and Freeform copy ink as a PencilKit drawing, with a picture of it for everyone else.
        @Test func handwritingFromAnotherAppStaysHandwriting() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            var stroke = Stroke(
                inkType: "com.apple.ink.pencil", color: RGBA(r: 0.8, g: 0.1, b: 0.2), createdAt: 1_700_000_000,
                randomSeed: 7,
                points: (0..<12).map {
                    StrokePoint(
                        x: Double($0) * 8, y: Double($0 % 3) * 5, timeOffset: Double($0) / 60, width: 5, height: 5,
                        opacity: 1, force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
                })
            stroke.transform.tx = 30
            let copied = NSPasteboard(name: .init("acyl-\(UUID().uuidString)"))
            defer { copied.releaseGlobally() }
            let drawing = PKDrawing(strokes: [stroke.pkStroke, stroke.pkStroke])
            copied.clearContents()
            // This is how the other app writes it. Nothing here keeps ink like that.
            // nosemgrep: acyl-no-pencilkit-blob
            copied.setData(drawing.dataRepresentation(), forType: .init(Stroke.pasteboardType))
            copied.setData(try picture(), forType: .png)

            await model.paste(from: GeneralPasteboard(board: copied))
            guard case .ink(let strokes) = editor.board.items.first?.content else {
                Issue.record("\(editor.board.items)")
                return
            }
            #expect(strokes.count == 2 && strokes[0].inkType == stroke.inkType && strokes[0].points.count == 12)
            #expect(abs(strokes[0].color.r - 0.8) < 0.01 && abs(strokes[0].points[3].width - 5) < 0.1)
            #expect(model.error == nil && editor.selection == [editor.board.items[0].id])

            copied.clearContents()
            copied.setData(Data("not ink".utf8), forType: .init(Stroke.pasteboardType))
            copied.setData(try picture(), forType: .png)
            await model.paste(from: GeneralPasteboard(board: copied))
            #expect(editor.board.items.count == 2, "a picture is better than nothing")
        }
    }
#endif
