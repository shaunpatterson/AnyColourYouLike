#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Testing
    import UniformTypeIdentifiers

    @testable import AnyColourUI

    /// Reading the real Mac pasteboard, on a private one.
    @MainActor
    struct MacPasteboardTests {
        @Test func readsWhatOtherAppsPutThere() async throws {
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let pasteboard = GeneralPasteboard(board: board)
            func read(_ values: [NSPasteboard.PasteboardType: Data]) -> [Incoming] {
                board.clearContents()
                for (type, data) in values { board.setData(data, forType: type) }
                return pasteboard.contents()
            }

            #expect(read([.string: Data("hello".utf8)]) == [.text("hello")])
            let address = "https://example.org/"
            #expect(read([.URL: Data(address.utf8)]) == URL(string: address).map { [.link($0)] })
            let png = try picture()
            #expect(read([.png: png]) == [.image(png)])
            let tiff = try #require(NSBitmapImageRep(data: png)?.tiffRepresentation)
            let converted = read([.tiff: tiff])
            guard case .image(let bytes) = converted.first else {
                Issue.record("a screenshot's TIFF is an image")
                return
            }
            #expect(bytes.starts(with: [0x89, 0x50]), "stored as PNG")
            let pdf = try await document(pages: 1)
            #expect(read([.pdf: pdf]) == [.pdf(pdf)])

            let file = root.appending(path: "notes.txt")
            try Data("inside".utf8).write(to: file)
            let copied = read([.fileURL: Data(file.absoluteString.utf8), .string: Data("notes.txt".utf8)])
            #expect(copied == [.file(Data("inside".utf8), name: "notes.txt")])
            #expect(read([.fileURL: Data(root.absoluteString.utf8)]).isEmpty, "folders are refused")
        }

        @Test func boardCopiesAreMarkedAndImagesWritten() throws {
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            let pasteboard = GeneralPasteboard(board: board)
            pasteboard.claimForBoardItems(text: "two words")
            #expect(pasteboard.holdsBoardItems && board.string(forType: .string) == "two words")
            pasteboard.claimForBoardItems(text: "")
            #expect(pasteboard.holdsBoardItems)
            let png = try picture()
            pasteboard.write(png: png)
            #expect(!pasteboard.holdsBoardItems)
            #expect(pasteboard.contents() == [.image(png)])
        }

        @Test func aDragLandsWhereItIsDropped() async throws {
            let drag = NSPasteboard.withUniqueName()
            defer { drag.releaseGlobally() }
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)

            drag.clearContents()
            #expect(!model.accept(drag: drag, at: .zero))
            drag.setString("dropped", forType: .string)
            #expect(model.accept(drag: drag, at: Point(x: 40, y: 50)))
            let deadline = ContinuousClock.now + .seconds(5)
            while editor.board.items.isEmpty, ContinuousClock.now < deadline {
                await Task.yield()
            }
            #expect(editor.board.items.map(\.text) == ["dropped"])
            #expect(editor.board.items.first?.frame.center == Point(x: 40, y: 50))
        }
    }

    /// Drops and iPad pastes arrive as item providers.
    @MainActor
    struct ItemProviderTests {
        @Test func providersAreReadByKind() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let png = try picture()
            let address = try #require(URL(string: "https://example.org/"))
            let file = root.appending(path: "table.csv")
            try Data("a,b".utf8).write(to: file)
            func offer(_ type: UTType, _ data: Data) -> NSItemProvider {
                let provider = NSItemProvider()
                provider.registerDataRepresentation(for: type, visibility: .all) { done in
                    done(data, nil)
                    return nil
                }
                return provider
            }
            let named = offer(.plainText, Data("read me".utf8))
            named.suggestedName = "readme"

            let found = await Incoming.load([
                offer(.utf8PlainText, Data("some words".utf8)), offer(.url, Data(address.absoluteString.utf8)),
                offer(.png, png), named, offer(.fileURL, Data(file.absoluteString.utf8)), NSItemProvider(),
            ]).value
            #expect(
                found == [
                    .text("some words"), .link(address), .image(png),
                    .file(Data("read me".utf8), name: "readme.txt"), .file(Data("a,b".utf8), name: "table.csv"),
                ])
        }
    }
#endif
