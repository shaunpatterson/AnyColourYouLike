#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// Keys people choose for themselves, pressed in a real window with a real menu.
    @MainActor @Suite(.oneWindow, .serialized)
    struct KeyShortcutTests {
        private static let commandJ = Keystroke(.character("j"), command: true)

        private func withDesk(_ body: (KeyDesk) async throws -> Void) async throws {
            let desk = try await KeyDesk()
            do { try await body(desk) } catch {
                await desk.close()
                throw error
            }
            await desk.close()
        }

        @Test func aNewKeyWorksAndTheOldOneNoLongerDoes() async throws {
            try await withDesk { desk in
                #expect(desk.shown("Duplicate") == "d")
                try desk.press("d", .command)
                #expect(desk.count == 2)

                #expect(try desk.give(Self.commandJ, to: "Duplicate") == nil)
                try await eventually("the menu shows it") { desk.shown("Duplicate") == "j" }
                try desk.press("d", .command)
                #expect(desk.count == 2)
                try desk.press("j", .command)
                #expect(desk.count == 3)

                // As if the app had been quit and opened again.
                KeyStore.shared = KeyStore(defaults: desk.defaults)
                #expect(KeysSession(board: desk.board).hasChoices)
                try desk.press("j", .command)
                #expect(desk.count == 4)
            }
        }

        /// Undo is on the toolbar as well as in the menus.
        @Test func aButtonOutsideTheMenusFollowsTheSameChoice() async throws {
            try await withDesk { desk in
                #expect(try desk.give(Self.commandJ, to: "Undo") == nil)
                try await eventually("the menu shows it") { desk.shown("Undo") == "j" }
                try desk.press("z", .command)
                #expect(desk.count == 1)
                try desk.press("j", .command)
                #expect(desk.editor.board.items.isEmpty)
            }
        }

        @Test func aClashIsRefusedByNameAndChangesNothing() async throws {
            try await withDesk { desk in
                let undo = Keystroke(.character("z"), command: true)
                let refusal = try #require(try desk.give(undo, to: "Duplicate"))
                #expect(refusal.text(\.symbols) == "⌘Z is already used by “Undo”.")
                #expect(refusal.text(\.words) == "Command Z is already used by “Undo”.")
                #expect([desk.shown("Duplicate"), desk.shown("Undo")] == ["d", "z"])
                // Not in any menu, but a key of the app all the same.
                let child = Keystroke(.special(.enter), command: true)
                #expect(try desk.give(child, to: "Duplicate") == .taken(child, by: "Add Child Topic"))
                #expect(!KeysSession(board: desk.board).hasChoices)
            }
        }

        @Test func aKeyIsRemovedPutBackAndAllAreRestored() async throws {
            try await withDesk { desk in
                let session = try desk.choosing("Duplicate")
                session.remove()
                try await eventually("the menu has no key for it") { desk.shown("Duplicate")?.isEmpty == true }
                try desk.press("d", .command)
                #expect(desk.count == 1)
                session.useDefault()
                try await eventually("it is back") { desk.shown("Duplicate") == "d" }
                session.choose(try #require(session.chosen))
                session.press([Self.commandJ])
                #expect(
                    try desk.give(Keystroke(.character("d"), command: true), to: "Stack into Columns by Color") == nil)
                session.useDefault()
                #expect(session.refusal?.text(\.symbols) == "⌘D is already used by “Stack into Columns by Color”.")
                session.restoreAll()
                try await eventually("all are back") { desk.shown("Duplicate") == "d" }
                #expect(desk.shown("Stack into Columns by Color")?.isEmpty == true)
                #expect(!session.hasChoices)
            }
        }

        @Test func aBareLetterIsTextWhereTextIsTyped() async throws {
            try await withDesk { desk in
                #expect(try desk.give(Keystroke(.character("y")), to: "Duplicate") == nil)
                #expect(try desk.give(Keystroke(.character("y"), option: true), to: "Select All") == nil)
                try await eventually("the menu shows it") { desk.shown("Duplicate") == "y" }
                try desk.press("y", [])
                #expect(desk.count == 2)

                let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 99, height: 20))
                desk.app.window.contentView?.addSubview(field)
                desk.app.window.makeFirstResponder(field)
                desk.editor.selection = []
                try desk.press("y", [])
                try desk.press("y", .option)
                #expect(desk.count == 2 && desk.editor.selection.isEmpty)
                #expect(field.stringValue.first == "y")

                // And on the board itself.
                desk.board.controller.editingItem = desk.editor.board.items[0].id
                try await eventually("the note can be typed in") {
                    desk.app.window.firstResponder is RichTextNSView
                }
                try desk.press("y", [])
                desk.board.controller.editingItem = nil
                #expect(desk.count == 2 && desk.editor.board.items[0].text.contains("y"))
            }
        }

        @Test func aToggleKeepsItsKeyWhenItsTitleChanges() async throws {
            try await withDesk { desk in
                #expect(try desk.give(Self.commandJ, to: "Show or Hide Format Inspector") == nil)
                try await eventually("the menu shows it") { desk.shown("Show Format Inspector") == "j" }
                try desk.press("j", .command)
                #expect(desk.board.panels.inspector)
                try await eventually("the title has changed") { desk.shown("Hide Format Inspector") == "j" }
                try desk.press("j", .command)
                #expect(!desk.board.panels.inspector)
            }
        }

        @Test func theCanvasFollowsALineWithTheKeyChosenForIt() async throws {
            try await withDesk { desk in
                let far = desk.editor.insert(
                    .sticky(Sticky(frame: Rect(x: 400, y: 0, width: 99, height: 99))), select: false)
                let near = try #require(desk.editor.selection.first)
                try #require(desk.board.controller.connect(near, to: far) != nil)
                desk.editor.selection = [near]
                #expect(try desk.give(Keystroke(.character("y")), to: "Outline: Follow Line") == nil)
                #expect(try desk.give(Keystroke(.character("j")), to: "Zoom to Fit") == nil)
                try await eventually("the menu shows both") {
                    desk.shown("Follow Line") == "y" && desk.shown("Zoom to Fit") == "j"
                }
                try desk.press("j", [])
                #expect(desk.editor.selection == [near])
                try desk.press("y", [])
                #expect(desk.editor.selection == [far])
            }
        }

        @Test func findAToolAndAddLinkShareTheirKeyUntilOneIsMoved() async throws {
            try await withDesk { desk async throws in
                #expect([desk.shown("Find a Tool…"), desk.shown("Add Link…")] == ["k", ""])
                let commandK = Keystroke(.character("k"), command: true)
                #expect(try desk.give(commandK, to: "Duplicate") != nil)
                #expect(try desk.give(Self.commandJ, to: "Find a Tool…") == nil)
                #expect(try desk.give(commandK, to: "Find a Tool…") == nil, "it may go back")
            }
        }

        /// Two commands with one name would share a key, and what is the person's own has none.
        @Test func everyCommandIsListedOnceAndNothingOfThePersonsOwn() async throws {
            try await withDesk { desk in
                let board = desk.board
                await board.model.keepOwnThings()
                let rows = KeysSession(board: board).groups.flatMap(\.rows)
                #expect(Dictionary(grouping: rows, by: \.id).filter { $0.value.count > 1 }.keys.sorted().isEmpty)
                #expect(rows.count > 150)
                let titles = Set(FoundCommand.all(board).map(\.title))
                for own in ["Link to Board: Plans", "Text Style: My Look"] {
                    #expect(titles.contains(own) && !rows.contains { $0.id == own })
                }
            }
        }

        @Test func keysArePressedInTheSheetAndNothingElseHappens() async throws {
            try await withDesk { desk in
                let sheet = try await KeysSheet(board: desk.board, of: "Duplicate")
                try await sheet.listen()
                try sheet.press("d", .option)
                #expect(sheet.session.key(of: sheet.row) == Keystroke(.character("d"), option: true))

                try await sheet.listen()
                let steps = desk.editor.revision
                try sheet.press("z", .command)
                #expect(desk.editor.revision == steps && desk.count == 1, "Undo did not run")
                try await eventually("it says who has them") {
                    sheet.control("keyRefusal")?.value == "Command Z is already used by “Undo”."
                }
                try sheet.press("j", .command)
                try await eventually("the row has the key") { sheet.shown == "Command J" }
                #expect(desk.count == 1 && !sheet.session.isListening)
                sheet.close()
            }
        }

        @Test func aKeyIsPutBackAndRemovedInTheSheet() async throws {
            try await withDesk { desk in
                #expect(try desk.give(Self.commandJ, to: "Duplicate") == nil)
                let sheet = try await KeysSheet(board: desk.board, of: "Duplicate")
                try await sheet.listen()
                sheet.control("keyDefault")?.press()
                try await eventually("it has its default") { sheet.shown == "Command D" }
                sheet.control("keyRemove")?.press()
                try await eventually("it has none") { sheet.shown == "No shortcut" }
                try await sheet.listen()
                try Keyboard(window: sheet.window).escape()
                #expect(!sheet.session.isListening && sheet.session.key(of: sheet.row) == nil)
                sheet.close()
            }
        }
    }

    /// The list of shortcuts on screen, with the row of one command.
    @MainActor
    private final class KeysSheet {
        let session: KeysSession
        let row: KeysSession.Row
        let window: NSWindow

        init(board: BoardContext, of name: String) async throws {
            session = KeysSession(board: board)
            session.query = name
            row = try #require(session.groups.flatMap(\.rows).first { $0.id == name })
            window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 480, height: 560), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: KeysView(session: session))
            window.makeKeyAndOrderFront(nil)
            try await eventually("the command is listed") { control("key-\(name)") != nil }
        }

        /// The key as VoiceOver says it.
        var shown: String? { control("key-\(row.id)")?.value }

        func control(_ name: String) -> Control? { window.contentView.flatMap { Control(node: $0).find(name) } }

        /// Chooses the row, and waits until it takes keys.
        func listen() async throws {
            control("key-\(row.id)")?.press()
            try await eventually("keys are listened for") { window.firstResponder is KeyCaptureView }
        }

        func press(_ key: String, _ flags: NSEvent.ModifierFlags) throws {
            try NSApplication.shared.press(key, flags, in: window)
        }

        func close() { window.close() }
    }

    private extension AppModel {
        /// Another board and a saved text style.
        func keepOwnThings() async {
            saveTextStyle(TextStyle(), as: "My Look")
            _ = try? await library.create(title: "Plans")
            await refresh()
        }
    }
#endif
