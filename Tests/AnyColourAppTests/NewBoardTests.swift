#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct NewBoardTests {
        private func withModel(_ body: (AppModel) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            try await body(model)
            await model.close()
        }

        @Test(arguments: Templates.starters)
        func everyStartingPointIsMadeSavedOpenedAndCleared(template: BoardTemplate) async throws {
            try await withModel { model in
                model.starting.isChoosing = true
                await model.start(with: template, on: Date(timeIntervalSince1970: 1_798_113_600))
                let controller = try #require(model.controller)
                let made = controller.editor.board
                #expect(made.title.hasPrefix("\(template.name), ") && made.title.contains("24") && model.error == nil)
                #expect(controller.offersToClearExamples && !controller.editor.canUndo && !model.starting.isChoosing)
                #expect(model.visibleRect?.contains(made.items[0].frame.center) == true)
                await model.close()
                await model.refresh()
                #expect(model.boards.map(\.title) == [made.title])
                #expect(await model.thumbnail(for: try #require(model.boards.first)) != nil)
                await model.open(made.id)
                let again = try #require(model.controller)
                #expect(again.editor.board == made)
                #expect(!again.offersToClearExamples, "what is opened again is the person's own")
            }
        }

        @Test func aBoardIsMadeInTheFolderThatIsShown() async throws {
            try await withModel { model in
                await model.createFolder(named: "School")
                let folder = try #require(model.folders.first?.id)
                model.filter = .folder(folder)
                model.starting.isChoosing = true
                await model.start(with: Templates.starters[0], on: Date())
                #expect(model.openInfo?.folder == folder && model.filter == .folder(folder))
            }
        }

        @Test func aSecondTapMakesNoSecondBoard() async throws {
            try await withModel { model in
                model.starting.isChoosing = true
                async let first: Void = model.start(with: Templates.starters[0], on: Date())
                async let second: Void = model.start(with: nil, on: Date())
                _ = await (first, second)
                #expect(model.boards.count == 1)
            }
        }

        @Test func theDayIsWrittenAsPeopleWriteIt() throws {
            let meeting = try #require(Templates.starters.first { $0.id == "meeting-notes" })
            let day = try #require(Calendar.current.date(from: DateComponents(year: 2_026, month: 12, day: 24)))
            func title(_ locale: String) -> String {
                BoardStart.title(of: meeting, on: day, in: Locale(identifier: locale))
            }
            #expect(title("en_US") == "Meeting, December 24")
            #expect(title("en_GB") == "Meeting, 24 December")
        }

        @Test func whoAlwaysStartsBlankIsNotAsked() async throws {
            let name = "new-\(UUID().uuidString)"
            let defaults = try #require(UserDefaults(suiteName: name))
            defer { defaults.removePersistentDomain(forName: name) }
            try await withModel { model in
                await model.askForNewBoard(in: defaults)
                #expect(model.starting.isChoosing && model.editor == nil)
                model.starting.isChoosing = false
                defaults.set(true, forKey: BoardStart.alwaysBlankKey)
                await model.askForNewBoard(in: defaults)
                #expect(!model.starting.isChoosing && model.editor?.board.items.isEmpty == true)
            }
        }

        @Test func theMenuCommandAndLinksStartAtOnceAndTheOtherCommandAsks() async throws {
            try await withModel { model in
                let commands = NewBoardItem(model: model).entries.compactMap { entry in
                    if case .command(let command) = entry { command } else { nil }
                }
                #expect(commands.map(\.shortcut?.modifiers) == [.command, [.command, .shift]])
                commands[0].run()
                try await eventually("a board is open") { model.editor != nil }
                #expect(model.editor?.title == "Untitled" && !model.starting.isChoosing)
                await model.handle(try #require(URL(string: "anycolour://new?title=Plans")))
                #expect(model.editor?.title == "Plans" && !model.starting.isChoosing)
                commands[1].run()
                #expect(model.starting.isChoosing)
            }
        }

        @Test func aNewBoardIsPutInViewAgainUntilItIsMoved() async throws {
            try await withModel { model in
                model.starting.isChoosing = true
                await model.start(with: Templates.starters[0], on: Date())
                let controller = try #require(model.controller)
                let area = try #require(controller.editor.board.items.map(\.bounds).reduce(nil) { $0?.union($1) ?? $1 })
                for size in [CGSize(width: 1_300, height: 760), CGSize(width: 420, height: 900)] {
                    model.viewSize = size
                    model.frameNewBoard()
                    let seen = try #require(model.visibleRect)
                    #expect(seen.encloses(area) && controller.viewport.zoom <= 1)
                    let bottom = controller.viewport.toView(Point(x: 0, y: area.maxY)).y
                    #expect(bottom < size.height - ExamplesBar.room, "the question hides none of it")
                }
                controller.viewport.pan(by: Point(x: 50, y: 0))
                let moved = controller.viewport
                model.viewSize = CGSize(width: 1_300, height: 760)
                model.frameNewBoard()
                #expect(controller.viewport == moved)
            }
        }

        @Test func picturesAreKeptAndDrawnAgainForDarkMode() async throws {
            let starting = BoardStart()
            let light = try #require(await starting.picture(of: Templates.all[0], inDarkMode: false))
            #expect(await starting.picture(of: Templates.all[0], inDarkMode: false) === light)
            let dark = try #require(await starting.picture(of: Templates.all[0], inDarkMode: true))
            #expect(dark !== light)
            #expect(await starting.picture(of: nil, inDarkMode: true) !== dark)
        }

        // MARK: In a window

        private func openSheet(of app: Harness) async throws -> NSWindow {
            askForControls()
            let shows = { (app.window.attachedSheet?.contentView).map { Control(node: $0).find("start-blank") != nil } }
            try await app.until("the sheet is open") { shows() == true }
            return try #require(app.window.attachedSheet)
        }

        @Test func returnInTheSheetMakesABlankBoard() async throws {
            let app = try Harness(root: temporaryRoot())
            await app.model.askForNewBoard(in: try #require(UserDefaults(suiteName: "new-\(UUID().uuidString)")))
            let sheet = try await openSheet(of: app)
            let key = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: sheet.windowNumber,
                    context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
            #expect(sheet.performKeyEquivalent(with: key))
            try await app.until("a blank board is open") { app.model.editor?.board.items.isEmpty == true }
            #expect(app.model.controller?.examples == nil)
            try await app.until("the sheet is gone") { app.window.attachedSheet == nil }
            await app.close()
        }

        @Test func aTemplateFromTheRestOpensAndItsExamplesAreClearedFromTheBar() async throws {
            let app = try Harness(root: temporaryRoot())
            app.model.starting.isChoosing = true
            let sheet = try await openSheet(of: app)
            func control(_ name: String, in window: NSWindow) async throws -> Control {
                var found: Control?
                try await app.until("\(name) is there") {
                    found = window.contentView.flatMap { Control(node: $0).find(name) }
                    return found != nil
                }
                return try #require(found)
            }
            #expect(Control(node: try #require(sheet.contentView)).find("start-kanban") == nil)
            try await control("allTemplates", in: sheet).press()
            try await control("start-kanban", in: sheet).press()
            try await app.until("the board is open") { app.model.editor?.title.hasPrefix("Kanban, ") == true }
            let count = try #require(app.model.editor?.board.items.count)
            try await control("clearExamples", in: app.window).press()
            #expect(app.model.editor?.board.items.count == count - 5)
            app.model.editor?.undo()
            try await control("keepExamples", in: app.window).press()
            #expect(
                app.model.editor?.board.items.count == count && app.model.controller?.offersToClearExamples == false)
            await app.close()
        }
    }
#endif
