#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct URLTests {
        @Test func linksAreReadIntoTheThreeThingsTheyMayDo() throws {
            func link(_ text: String) throws -> BoardLink? { BoardLink(try #require(URL(string: text))) }
            #expect(try link("anycolour://new") == .new(title: "Untitled"))
            #expect(try link("ANYCOLOUR://New?title=Q3%20plan%20%F0%9F%90%9D") == .new(title: "Q3 plan 🐝"))
            #expect(try link("anycolour://open/?title=Roadmap") == .open(title: "Roadmap"))
            #expect(try link("anycolour://note?text=one%0D%0Atwo%09three") == .note(text: "one\ntwo\tthree"))
        }

        @Test(arguments: [
            "https://new?title=a", "file:///etc/passwd", "anycolour:", "anycolour://", "anycolour:new?title=a",
            "anycolour://delete?title=a", "anycolour://open", "anycolour://note", "anycolour://open?title",
            "anycolour://open?title=", "anycolour://open?title=%20%20", "anycolour://new?name=a",
            "anycolour://new?title=a&title=b", "anycolour://note?text=a&board=b", "anycolour://open/../x?title=a",
            "anycolour://new/path?title=a", "anycolour://user@new?title=a", "anycolour://new:80?title=a",
            "anycolour://new?title=a#frag", "anycolour://new?title=two%0Alines", "anycolour://note?text=nul%00byte",
            "anycolour://note?text=%1B%5B2J", "anycolour://open?text=a", "anycolour://note?title=a",
        ])
        func hostileLinksAreRefused(_ text: String) {
            #expect(URL(string: text).flatMap(BoardLink.init) == nil)
        }

        @Test func linkLengthsAreBounded() throws {
            func link(_ verb: String, _ key: String, _ value: String) throws -> BoardLink? {
                BoardLink(try #require(URL(string: "anycolour://\(verb)?\(key)=\(value)")))
            }
            #expect(try link("new", "title", String(repeating: "a", count: 200)) != nil)
            #expect(try link("new", "title", String(repeating: "a", count: 201)) == nil)
            #expect(try link("note", "text", String(repeating: "a", count: 4_000)) != nil)
            #expect(try link("note", "text", String(repeating: "a", count: 4_001)) == nil)
            // One visible character, thousands of combining marks.
            #expect(try link("new", "title", "a" + String(repeating: "%CC%81", count: 500)) == nil)
            #expect(try link("note", "text", String(repeating: "%20", count: 20_000) + "a") == nil)
        }

        @Test func linksMakeShowAndAnnotateBoards() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            func follow(_ text: String) async throws { await model.handle(try #require(URL(string: text))) }

            // With no boards at all, a note makes one for itself.
            try await follow("anycolour://note?text=first")
            #expect(model.editor?.board.title == "Notes")
            #expect(model.editor?.board.items.map(\.text) == ["first"])

            try await follow("anycolour://new?title=Plan")
            #expect(model.editor?.board.title == "Plan" && model.editor?.board.items.isEmpty == true)
            try await follow("anycolour://note?text=second")
            try await follow("anycolour://note?text=third")
            let notes = try #require(model.editor?.board.items)
            #expect(notes.map(\.text) == ["second", "third"])
            #expect(notes[0].frame.x != notes[1].frame.x, "the second note must not hide the first")

            try await follow("anycolour://open?title=notes")
            #expect(model.editor?.board.title == "Notes")

            // With nothing open, the note goes on the board last worked on.
            await model.close()
            try await follow("anycolour://note?text=later")
            #expect(model.editor?.board.title == "Plan")
            #expect(model.editor?.board.items.count == 3)
            #expect(model.error == nil)

            try await follow("anycolour://open?title=Nowhere")
            #expect(model.error == "There is no board called “Nowhere”.")
            #expect(model.editor?.board.title == "Plan")
        }

        @Test func aBadLinkChangesNothingAndSaysSo() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.handle(URL(filePath: "/etc/passwd"))
            #expect(model.error == nil && model.editor == nil, "files are not ours to open")
            await model.handle(try #require(URL(string: "anycolour://erase?everything=1")))
            #expect(model.error == "That link could not be understood.")
            #expect(model.boards.isEmpty && model.editor == nil)
        }

        @Test func linksDoNotGetPastABoardLock() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.handle(try #require(URL(string: "anycolour://new?title=Secret")))
            let secret = try #require(model.editor?.board.id)
            model.authenticate = { _ in true }
            await model.setLocked(secret, true)
            model.authenticate = { _ in false }

            // Open on screen already: adding to it still needs the owner.
            await model.handle(try #require(URL(string: "anycolour://note?text=spy")))
            #expect(model.editor?.board.items.isEmpty == true)

            await model.close()
            await model.handle(try #require(URL(string: "anycolour://open?title=Secret")))
            #expect(model.editor == nil)
            await model.handle(try #require(URL(string: "anycolour://note?text=spy")))
            #expect(model.editor?.board.title == "Notes", "a locked board is passed over")

            model.authenticate = { _ in true }
            await model.open(secret)
            #expect(model.editor?.board.items.isEmpty == true)
        }
    }
#endif
