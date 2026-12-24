#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct ToDoAppTests {
        @Test func aTickInEitherPlaceShowsInBothAndCanBeUndone() async throws {
            let diary = try Diary()
            try await diary.board("Home", checklistNote(0, "milk", "eggs"))
            let editor = try #require(diary.model.editor)
            #expect(await diary.shown() == ["undated: milk", "undated: eggs"])

            await diary.model.toDos.toggle(try await diary.toDo("milk"))
            #expect(editor.board.toDos.map(\.words) == ["eggs"])
            #expect(await diary.shown() == ["undated: milk ✓", "undated: eggs"], "it stays, to put a slip right")
            editor.undo()
            await diary.model.flush()
            #expect(await diary.shown() == ["undated: milk", "undated: eggs"])

            // As a tap on the board does it.
            let eggs = try await diary.toDo("eggs").id.box
            editor.toggleCheck(line: eggs.line, of: eggs.item)
            await diary.model.flush()
            #expect(await diary.shown() == ["undated: milk"])
            #expect(diary.model.error == nil)
        }

        @Test func aClosedBoardIsTickedOnDiskAndASlipCanBePutRight() async throws {
            let diary = try Diary()
            let home = try await diary.board("Home", checklistNote(0, "milk", "eggs"))
            await diary.model.close()
            let model = diary.model
            await model.toDos.toggle(try await diary.toDo("milk"))
            #expect(try await model.library.open(home).toDos.map(\.words) == ["eggs"])
            #expect(await diary.shown() == ["undated: milk ✓", "undated: eggs"])
            await model.toDos.toggle(try await diary.toDo("milk"))
            #expect(try await model.library.open(home).toDos.map(\.words) == ["milk", "eggs"])
            #expect(await diary.shown() == ["undated: milk", "undated: eggs"])
            let eggs = try await diary.toDo("eggs")
            async let twice: Void = model.toDos.toggle(eggs)
            await model.toDos.toggle(eggs)
            await twice
            #expect(await diary.shown() == ["undated: milk", "undated: eggs"], "two quick taps change nothing")
            await model.toDos.toggle(eggs)
            // Opened afresh, what is done is gone.
            model.filter = .all
            model.filter = .toDo
            #expect(await diary.shown() == ["undated: milk"])
            #expect(model.editor == nil && model.error == nil)
        }

        @Test func aLineThatIsGoneSaysSoAndIsNotShownAsDone() async throws {
            let diary = try Diary()
            try await diary.board("Home", checklistNote(0, "milk"))
            let milk = try await diary.toDo("milk")
            diary.model.editor?.delete()
            await diary.model.toDos.toggle(milk)
            #expect(diary.model.error?.contains("milk") == true)
            #expect(await diary.shown().isEmpty)
            diary.model.error = nil
            await diary.model.open(milk.id)
            #expect(diary.model.error != nil)
        }

        @Test func linesMoveBetweenHeadingsAtMidnight() async throws {
            let diary = try Diary()
            try await diary.board("Home", checklistNote(0, "a", "b", "c", "d", "e"))
            try diary.setDue(december(24, minute: 540), "a")
            try diary.setDue(december(23, minute: nil), "b")
            try diary.setDue(december(25, minute: nil), "c")
            try diary.setDue(december(24, minute: nil), "d")
            #expect(await diary.shown() == ["overdue: b", "today: d", "today: a", "later: c", "undated: e"])
            // A second before midnight in New York, and then midnight.
            diary.now = try Date("2026-12-25T04:59:59Z", strategy: .iso8601)
            #expect(await diary.shown()[1] == "today: d")
            diary.now = try Date("2026-12-25T05:00:00Z", strategy: .iso8601)
            #expect(await diary.shown() == ["overdue: b", "overdue: d", "overdue: a", "today: c", "undated: e"])
        }

        @Test func openingTheListAgainReadsNoBoardThatHasNotChanged() async throws {
            let diary = try Diary()
            for name in ["One", "Two", "Three"] { try await diary.board(name, checklistNote(0, name)) }
            await diary.model.close()
            #expect(await diary.shown().count == 3)
            let before = await diary.model.toDos.index.readings
            diary.model.filter = .all
            diary.model.showToDos()
            #expect(await diary.shown().count == 3)
            #expect(await diary.model.toDos.index.readings == before)
            await diary.model.toDos.toggle(try await diary.toDo("Two"))
            #expect(await diary.shown().count == 3)
            #expect(await diary.model.toDos.index.readings == before + 1)
        }

        @Test func aTapOpensTheBoardAtTheLine() async throws {
            let diary = try Diary()
            let model = diary.model
            let words = (0..<60).map { "line \($0)" }
            var long = checklistNote(4_000, "x")
            long.richText?.setText(words.joined(separator: "\n"))
            let home = try await diary.board("Home", checklistNote(0, "milk"), long)
            let work = try await diary.board("Work", checklistNote(0, "report"))
            #expect(model.isOpen(work))
            let last = try await diary.toDo("line 55")
            await model.open(last.id)
            #expect(model.isOpen(home) && model.editor?.selection == [last.id.box.item])
            #expect(model.toDos.sight?.isList == false)
            let item = try #require(model.editor?.item(last.id.box.item))
            let place = try #require(BoardRenderer.place(ofCheckBox: 55, in: item))
            #expect(try #require(model.visibleRect).contains(place) && item.frame.maxY < place.y - 500)
            #expect(try #require(model.controller).viewport.zoom >= 0.5, "big enough to read")

            // On the board that is open, without opening it again.
            let editor = try #require(model.editor)
            model.controller?.editingItem = last.id.box.item
            await model.open(try await diary.toDo("milk").id)
            #expect(model.editor === editor && model.controller?.editingItem == nil)
            #expect(editor.selectedItems.map(\.text) == ["milk"])

            let layer = editor.addLayer(named: "Later")
            editor.moveSelection(toLayer: layer)
            editor.setLayer(layer, hidden: true)
            await model.open(try await diary.toDo("milk").id)
            #expect(editor.selection.isEmpty && model.error?.contains("hidden layer") == true)
        }

        @Test func lockedBoardsAreLeftOutAndTheListSaysSo() async throws {
            let diary = try Diary()
            let model = diary.model
            try await diary.board("Home", checklistNote(0, "milk"))
            let payroll = try await diary.board("Payroll", checklistNote(0, "raise"))
            try diary.setDue(december(28, minute: nil), "raise")
            await model.turnReminders(on: true)
            #expect(await diary.shown().count == 2 && diary.reminders.reminders.map(\.words) == ["raise"])
            let raise = try await diary.toDo("raise")
            try await model.encryptForTest(payroll)
            // At once, although the board is still open.
            #expect(model.toDos.parts.flatMap(\.toDos).map(\.words) == ["milk"])
            #expect(await diary.shown() == ["undated: milk"] && model.toDos.list?.lockedBoards == 1)
            #expect(diary.reminders.reminders.isEmpty && !diary.reminders.open.contains(raise.id))
            await model.close()
            #expect(await diary.shown() == ["undated: milk"] && model.toDos.list?.lockedBoards == 1)
            for name in try FileManager.default.contentsOfDirectory(atPath: diary.root.path)
            where name.hasSuffix("json") {
                let file = try Data(contentsOf: diary.root.appending(path: name))
                #expect(!file.contains(Data("raise".utf8)), "\(name)")
            }
        }

        @Test func aTickMergesWithAnEditOfAnotherItemOnAnotherDevice() async throws {
            let (here, there) = (try Diary(), try Diary())
            let folder = temporaryRoot()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let home = try await here.board("Home", checklistNote(0, "milk", "eggs"), checklistNote(300, "paint"))
            #expect(await here.shown() == ["undated: milk", "undated: eggs", "undated: paint"], "as on the board")
            await here.model.syncing.choose(folder)
            await there.model.syncing.choose(folder)
            #expect(await there.shown().count == 3)

            // Ticked in the list there, while the board is closed; edited on the board here.
            await there.model.toDos.toggle(try await there.toDo("milk"))
            let paint = try await here.toDo("paint").id.box.item
            here.model.editor?.setText("red paint", of: paint)
            for model in [here.model, there.model, here.model] { await model.syncing.syncNow() }
            #expect(Set(await here.shown()) == ["undated: eggs", "undated: red paint"])
            there.model.toDos.begin()
            #expect(Set(await there.shown()) == ["undated: eggs", "undated: red paint"])
            #expect(try await there.model.library.open(home) == here.model.editor?.board)
        }
    }
#endif
