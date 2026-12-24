#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// A library, and an Inbox like the one the system copies shared files into.
    @MainActor
    private final class Sender {
        let model: AppModel
        let root = temporaryRoot()
        let inbox: URL
        let elsewhere: URL

        init() throws {
            inbox = root.appending(path: "Inbox")
            elsewhere = root.appending(path: "Elsewhere")
            model = try AppModel(root: root.appending(path: "library"))
            for folder in [inbox, elsewhere] {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            model.arrivals.inboxes = [inbox]
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        func file(_ name: String, _ data: Data, in folder: URL? = nil) throws -> URL {
            let url = (folder ?? inbox).appending(path: name)
            try data.write(to: url)
            return url
        }

        func file(_ name: String, _ text: String) throws -> URL { try file(name, Data(text.utf8)) }

        var contents: [Item.Content] { model.editor?.board.items.map(\.content) ?? [] }
        var left: [String] { (try? FileManager.default.contentsOfDirectory(atPath: inbox.path)) ?? [] }
    }

    private let canvas = #"{"nodes":[{"id":"a","type":"text","x":0,"y":0,"width":90,"height":50,"text":"Hi"}]}"#

    @MainActor
    struct ReceiveTests {
        @Test func aSharedPictureMakesABoardNamedAfterItWhenNoneIsOpen() async throws {
            let sender = try Sender()
            await sender.model.receive(try sender.file("Holiday plan.png", picture())).value
            #expect(sender.model.editor?.board.title == "Holiday plan" && sender.model.error == nil)
            guard case .picture(let picture) = sender.contents.first, sender.contents.count == 1 else {
                Issue.record("expected one picture")
                return
            }
            #expect(sender.model.images[picture.asset] != nil)
            #expect(sender.left.isEmpty, "the system's copy is not left taking up space")
        }

        @Test func aFileOpenedWhereItLivesIsNotDeleted() async throws {
            let sender = try Sender()
            let original = try sender.file("keep.png", picture(), in: sender.elsewhere)
            await sender.model.receive(original).value
            #expect(sender.contents.count == 1)
            #expect(FileManager.default.fileExists(atPath: original.path))

            // Nor is one that only looks as if it were in the Inbox.
            let nested = sender.inbox.appending(path: "../Elsewhere/keep.png")
            await sender.model.receive(nested).value
            #expect(FileManager.default.fileExists(atPath: original.path))
            #expect(ArrivalQueue.systemInboxes.isEmpty, "a Mac user's own Inbox folder is theirs")
        }

        @Test func filesSharedTogetherLandSideBySideOnTheOpenBoard() async throws {
            let sender = try Sender()
            await sender.model.newBoard()
            let open = try #require(sender.model.editor?.board.id)
            let first = sender.model.receive(try sender.file("a.png", picture()))
            sender.model.receive(try sender.file("b.txt", "Milk\nEggs"))
            sender.model.receive(try sender.file("c.webloc", webloc("https://example.org/page")))
            await first.value

            let items = try #require(sender.model.editor?.board.items)
            #expect(sender.model.editor?.board.id == open && sender.model.boards.count == 1)
            guard items.count == 3, case .picture = items[0].content, case .sticky(let note) = items[1].content,
                case .link(let link) = items[2].content
            else {
                Issue.record("expected a picture, a note and a link")
                return
            }
            #expect(note.text == "Milk\nEggs" && link.url == "https://example.org/page")
            #expect(items[0].frame.maxX < items[1].frame.minX && items[1].frame.maxX < items[2].frame.minX)
            sender.model.editor?.undo()
            #expect(sender.contents.isEmpty, "one share is one undo step")
        }

        @Test func aLaterArrivalDoesNotHideAnEarlierOne() async throws {
            let sender = try Sender()
            for name in ["a.txt", "b.txt"] { await sender.model.receive(try sender.file(name, name)).value }
            let items = try #require(sender.model.editor?.board.items)
            #expect(items.count == 2 && items[0].frame.center != items[1].frame.center)
        }

        @Test func drawingsAndWebAddressesAreUnderstood() async throws {
            let sender = try Sender()
            await sender.model.receive(try sender.file("plan.canvas", canvas)).value
            #expect(sender.model.editor?.board.title == "plan")
            #expect(sender.model.editor?.board.items.map(\.text) == ["Hi"])

            let shortcut = "[InternetShortcut]\r\nURL=https://example.org/\r\n"
            await sender.model.receive(try sender.file("site.url", shortcut)).value
            guard case .link(let link) = sender.contents.last else {
                Issue.record("expected a link")
                return
            }
            #expect(link.url == "https://example.org/")
        }

        @Test func aSharedDrawingBringsItsPictures() async throws {
            let sender = try Sender()
            // The smallest PNG there is: one clear pixel.
            let pixel =
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
            func image(_ id: String) -> String {
                #"{"id":"\#(id)","type":"image","x":0,"y":0,"width":40,"height":40,"fileId":"\#(id)"}"#
            }
            let text =
                #"{"type":"excalidraw","elements":[\#(image("a")),\#(image("gone"))],"#
                + #""files":{"a":{"mimeType":"image/png","dataURL":"data:image/png;base64,\#(pixel)"}}}"#
            await sender.model.receive(try sender.file("sketch.excalidraw", text)).value
            #expect(sender.contents.count == 1)
            #expect(sender.model.editor?.board.assets.count == 1)
            #expect(sender.model.error == "1 image could not be imported.")
        }

        @Test func aLongTextFileIsKeptWholeRatherThanCutShort() async throws {
            let sender = try Sender()
            await sender.model.receive(
                try sender.file("book.txt", String(repeating: "a", count: Incoming.textLimit + 1))
            ).value
            guard case .file(let card) = sender.contents.first else {
                Issue.record("expected a file card")
                return
            }
            #expect(card.name == "book.txt")
        }

        @Test func aWholeBoardBecomesABoardOfItsOwn() async throws {
            let sender = try Sender()
            await sender.model.newBoard()
            sender.model.insertSticker("🚀")
            let sent = try #require(await sender.model.copyForSharing())
            defer { try? FileManager.default.removeItem(at: sent.deletingLastPathComponent()) }
            let package = sender.inbox.appending(path: "Moon.anycolour")
            try FileManager.default.copyItem(at: sent, to: package)
            let first = try #require(sender.model.editor?.board.id)

            await sender.model.receive(package).value
            #expect(sender.model.boards.count == 2 && sender.model.editor?.board.id != first)
            #expect(sender.model.editor?.board.items.map(\.text) == ["🚀"])
            #expect(sender.left.isEmpty)
        }

        @Test(arguments: ["broken.canvas", "broken.excalidraw", "empty.txt", "missing.png", "broken.anycolour"])
        func whatCannotBeReadMakesNoBoardAndIsExplained(_ name: String) async throws {
            let sender = try Sender()
            let url =
                name.hasPrefix("missing")
                ? sender.inbox.appending(path: name) : try sender.file(name, name.hasPrefix("empty") ? "" : "{")
            await sender.model.receive(url).value
            #expect(sender.model.editor == nil && sender.model.boards.isEmpty)
            #expect(sender.model.error?.isEmpty == false && sender.left.isEmpty)
        }

        @Test func theReadableFilesOfAShareStillArrive() async throws {
            let sender = try Sender()
            let task = sender.model.receive(try sender.file("broken.canvas", "{"))
            sender.model.receive(try sender.file("fine.txt", "fine"))
            await task.value
            #expect(sender.model.editor?.board.items.map(\.text) == ["fine"])
            #expect(sender.model.error?.contains("broken.canvas") == true)
        }

        @Test func aLockedBoardIsNeverWrittenTo() async throws {
            let sender = try Sender()
            sender.model.authenticate = { _ in true }
            await sender.model.newBoard()
            let locked = try #require(sender.model.editor?.board.id)
            await sender.model.setLocked(locked, true)

            // Unlocked by its owner and on screen, and still not for other apps to write on.
            for (name, text) in [("note.txt", "hello"), ("plan.canvas", canvas)] {
                await sender.model.open(locked)
                await sender.model.receive(try sender.file(name, text)).value
                #expect(sender.model.editor?.board.id != locked && sender.contents.count == 1)
            }
            await sender.model.open(locked)
            #expect(sender.model.editor?.board.id == locked && sender.contents.isEmpty)
        }

        @Test func linksToBoardsStillGoWhereTheyDid() async throws {
            let sender = try Sender()
            await sender.model.opened(try #require(URL(string: "anycolour://new?title=Linked"))).value
            #expect(sender.model.editor?.board.title == "Linked")
        }

        private func webloc(_ address: String) throws -> Data {
            try PropertyListSerialization.data(fromPropertyList: ["URL": address], format: .binary, options: 0)
        }
    }
#endif
