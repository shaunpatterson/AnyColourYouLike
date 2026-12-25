#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Testing

    @testable import AnyColourUI

    /// Lists and spreadsheets from other apps.
    @MainActor
    struct RowPasteTests {
        private func withBoard(_ body: @MainActor (AppModel, Editor) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, editor) = try await openBoard(root)
            try await body(model, editor)
            await model.close()
        }

        /// A pasteboard of its own, as another app would leave the Mac's.
        private func withPasteboard(_ body: @MainActor (NSPasteboard) async throws -> Void) async rethrows {
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            board.clearContents()
            try await body(board)
        }

        private func command(_ model: AppModel) throws -> MenuCommand {
            let commands = PasteNotesItem(model: model).entries.compactMap {
                if case .command(let command) = $0 { command } else { nil }
            }
            return try #require(commands.first)
        }

        @Test func copiedCellsBecomeANoteForEachRow() async throws {
            try await withBoard { model, editor in
                try await withPasteboard { board in
                    // The first cell is empty, and spreadsheets add a picture of the cells.
                    board.setString("\tQty\tShop\nMilk\t2\t\"North\nStreet\"\n", forType: .string)
                    board.setData(try picture(), forType: .png)
                    await model.pasteAsNotes(from: GeneralPasteboard(board: board))
                }
                #expect(editor.board.items.map(\.text) == ["Qty\nShop", "Milk\n2\nNorth\nStreet"])
                #expect(editor.board.items.allSatisfy(\.isNote) && model.error == nil)
                #expect(editor.selection == Set(editor.board.items.map(\.id)) && model.controller?.tool == .select)
                editor.undo()
                #expect(editor.board.items.isEmpty && !editor.canUndo)
            }
        }

        @Test func aLongListIsShownWhole() async throws {
            try await withBoard { model, editor in
                let pasteboard = FakePasteboard()
                pasteboard.things = [.text((1...500).map { "- Idea \($0)" }.joined(separator: "\n"))]
                await model.pasteAsNotes(from: pasteboard)
                #expect(editor.board.items.map(\.text) == (1...500).map { "Idea \($0)" })
                let seen = try #require(model.visibleRect)
                #expect(editor.board.items.allSatisfy { seen.encloses($0.frame) })
            }
        }

        @Test func ordinaryPasteStillMakesOneNote() async throws {
            try await withBoard { model, editor in
                let list = "- milk\n- eggs"
                await withPasteboard { board in
                    board.setString(list, forType: .string)
                    await model.paste(from: GeneralPasteboard(board: board))
                }
                #expect(editor.board.items.map(\.text) == [list])
            }
        }

        @Test func whatIsLeftOutIsSaid() async throws {
            try await withBoard { model, editor in
                let pasteboard = FakePasteboard()
                pasteboard.things = [.text("short\n" + String(repeating: "x", count: RowList.textLimit + 1))]
                await model.pasteAsNotes(from: pasteboard)
                #expect(editor.board.items.count == 2)
                #expect(model.error == "1 row was too long for a note, so the end was left out.")
                model.error = nil

                for things in [[], [Incoming.image(Data([1]))], [.text(" \n ")], [.file(Data([1]), name: "a.zip")]] {
                    pasteboard.things = things
                    await model.pasteAsNotes(from: pasteboard)
                    #expect(model.error?.isEmpty == false)
                    model.error = nil
                }
                pasteboard.things = [.text(String(repeating: "x", count: 33 << 20))]
                await model.pasteAsNotes(from: pasteboard)
                #expect(model.error == "That is too much to paste at once. Copy a part of it.")
                #expect(editor.board.items.count == 2)
            }
            let many = try RowList(pasted: String(repeating: "a\n", count: RowList.rowLimit + 2))
            let limit = RowList.rowLimit.formatted()
            #expect(many.whatIsMissing == "Only the first \(limit) rows became notes. 2 more were left out.")
        }

        @Test func aCopiedFileOfRowsCanBePastedToo() async throws {
            try await withBoard { model, editor in
                let pasteboard = FakePasteboard()
                pasteboard.things = [.file(Data("a;b\nc;d".utf8), name: "List.CSV")]
                await model.pasteAsNotes(from: pasteboard)
                pasteboard.things = [.file(Data("1. e\n2. f".utf8), name: "list.txt")]
                await model.pasteAsNotes(from: pasteboard)
                #expect(editor.board.items.map(\.text) == ["a\nb", "c\nd", "e", "f"])
                pasteboard.things = [.file(Data([0, 1]), name: "broken.tsv")]
                await model.pasteAsNotes(from: pasteboard)
                #expect(model.error == "That file could not be read.")
            }
        }

        @Test func theCommandIsOfferedWhenThereMayBeWords() async throws {
            try await withBoard { model, editor in
                try await withPasteboard { board in
                    let pasteboard = GeneralPasteboard(board: board)
                    model.lookAtClipboard(pasteboard)
                    #expect(try !command(model).isEnabled)
                    board.setString("words", forType: .string)
                    model.lookAtClipboard(pasteboard)
                    #expect(try command(model).isEnabled)
                    board.clearContents()
                    board.setData(try picture(), forType: .png)
                    model.lookAtClipboard(pasteboard)
                    #expect(try !command(model).isEnabled)
                    board.clearContents()
                    board.setString("file:///tmp/list.csv", forType: .fileURL)
                    model.lookAtClipboard(pasteboard)
                    #expect(try command(model).isEnabled && pasteboard.words() == nil)
                }
                #expect(editor.board.items.isEmpty)
            }
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            model.clipboardHoldsWords = true
            #expect(try !command(model).isEnabled, "there is no board to paste on")
        }

        // MARK: Files

        @Test func aDroppedFileOfRowsLandsWhereItIsDropped() async throws {
            try await withBoard { model, editor in
                let root = temporaryRoot()
                defer { try? FileManager.default.removeItem(at: root) }
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let file = root.appending(path: "stickies.csv")
                try Data("One,\"1,5\"\nTwo,x\n".utf8).write(to: file)
                try await withPasteboard { drag in
                    drag.setString(file.absoluteString, forType: .fileURL)
                    #expect(model.accept(drag: drag, at: Point(x: 90, y: 70)))
                    try await eventually("the notes are there") { editor.board.items.count == 2 }
                }
                #expect(editor.board.items.map(\.text) == ["One\n1,5", "Two\nx"])
                #expect(editor.selectionFrame?.center == Point(x: 90, y: 70))
                editor.undo()

                // With something else, and one that has nothing in it, which is still a file.
                await model.take(
                    dropped: [
                        .text("words"), .file(Data("a\tb".utf8), name: "t.tsv"), .file(Data([0]), name: "bad.csv"),
                    ], at: .zero)
                #expect(editor.board.items.map(\.text) == ["words", "bad.csv", "a\nb"])
                #expect(editor.board.items.contains { if case .file = $0.content { true } else { false } })
                let frames = editor.board.items.map(\.frame)
                #expect(frames.indices.allSatisfy { i in !frames[(i + 1)...].contains { $0.intersects(frames[i]) } })
            }
        }

        @Test func anOpenedFileOfRowsMakesABoardOfNotes() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root.appending(path: "library"))
            let file = root.appending(path: "Miro export.csv")
            // Longer than a text that is shown as words, and with a formula, which stays one.
            let rows = (1...500).map { "\"Sticky \($0), with\nmore words\",=A\($0)*2" }
            try Data(("\u{FEFF}" + rows.joined(separator: "\r\n")).utf8).write(to: file)
            await model.receive(file).value
            #expect(model.editor?.board.title == "Miro export" && model.error == nil)
            #expect(
                model.editor?.board.items.map(\.text)
                    == (1...500).map { "Sticky \($0), with\nmore words\n=A\($0)*2" })
            #expect(model.editor?.board.items.allSatisfy(\.isNote) == true)
            await model.close()
        }
    }
#endif
