#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct SecondScreenTests {
        @Test func aHeldPictureStandsStillWhateverThePresenterDoes() async throws {
            let room = try await Classroom()
            let model = room.model
            // The answer, under a cover.
            try room.paint(Rect(x: 100, y: 160, width: 40, height: 40), .red)
            let cover = try room.paint(Rect(x: 80, y: 140, width: 80, height: 80), .blue)
            try room.editor.setCover(true)
            try room.editor.selection = []
            let before = try room.picture()
            #expect(try room.isRed(160, 90) && !room.isRed(60, 90))

            model.showAudience(.held)
            #expect(try room.picture().difference(from: before) <= 4)
            let held = try room.picture()
            func expectStill(_ what: Comment) throws { #expect(try room.picture().difference(from: held) == 0, what) }

            try room.controller.toggleCover(cover)
            try expectStill("uncovering")
            try room.write(from: Point(x: 100, y: 60), to: Point(x: 500, y: 60))
            try expectStill("writing")
            try room.controller.viewport.pan(by: Point(x: -200, y: -80))
            model.zoom(by: 2)
            try expectStill("scrolling and zooming")
            await model.close()
            try expectStill("closing the board")
            await model.newBoard()
            try room.paint(try #require(model.visibleRect), .green)
            try expectStill("opening another board")
            model.showAudience(.held)
            try expectStill("holding again")

            model.showAudience(.following)
            let now = try room.color(160, 90)
            #expect(now.greenComponent > now.redComponent, "the present state")
            await room.close()
        }

        @Test func aHeldPictureFitsAScreenOfAnotherSize() async throws {
            let room = try await Classroom()
            room.model.showAudience(.held)
            try room.controller.viewport.pan(by: Point(x: -300, y: -160))
            room.resize(640, 480)
            #expect(try room.isRed(320, 240) && !room.isRed(20, 80))
            #expect(try room.color(320, 20).brightnessComponent < 0.05, "nothing new shows in the room above")
            await room.close()
        }

        @Test func theWholePageIgnoresScrollAndZoomButShowsNewInk() async throws {
            let room = try await Classroom()
            // The page fills the height of the screen, 90 of its 320 points wide. Its neighbor has the answers.
            try room.editor.addFrame(Rect(x: 280, y: 80, width: 100, height: 200))
            try room.editor.addFrame(Rect(x: 400, y: 80, width: 100, height: 200))
            try room.paint(Rect(x: 400, y: 80, width: 100, height: 200), .red)
            room.model.showAudience(.wholePage)
            #expect(room.model.audiencePageName == "Frame 1")
            let page = try room.picture()
            #expect(try room.color(300, 90).brightnessComponent < 0.05, "the next page stays out of sight")

            try room.controller.viewport.pan(by: Point(x: -90, y: 30))
            room.model.zoom(by: 1.7)
            #expect(try room.picture().difference(from: page) == 0)
            #expect(try !room.isRed(160, 160))
            try room.write(from: Point(x: 290, y: 260), to: Point(x: 370, y: 260))
            #expect(try room.isRed(160, 162))
            await room.close()
        }

        @Test func thePageTurnsWhenThePresenterSaysSo() async throws {
            let room = try await Classroom()
            let model = room.model
            let first = try room.editor.addFrame(Rect(x: 280, y: 80, width: 100, height: 200))
            let second = try room.editor.addFrame(Rect(x: 1_280, y: 80, width: 100, height: 200))
            try room.paint(Rect(x: 1_280, y: 80, width: 100, height: 200), .red)
            model.showAudience(.wholePage)
            #expect(model.nextAudiencePage == nil)
            try room.controller.viewport.pan(by: Point(x: -1_000, y: 0))
            #expect(model.nextAudiencePage?.id == second)
            #expect(try !room.isRed(140, 20))
            model.showAudience(.wholePage)
            #expect(try room.isRed(140, 20) && model.nextAudiencePage == nil)

            // Without its frame, the page is still what it was.
            try room.editor.select(second)
            try room.editor.removeFrames()
            #expect(try room.isRed(140, 20))
            // On another board, the page is one of that board.
            await model.newBoard()
            #expect(model.audiencePageName == nil && model.audience.mode == .wholePage)
            #expect(first != second)
            await room.close()
        }

        @Test func withoutPagesTheWholeBoardShows() async throws {
            let room = try await Classroom()
            room.model.showAudience(.wholePage)
            try room.controller.viewport.pan(by: Point(x: 5_000, y: 5_000))
            let board = try room.picture()
            try room.paint(Rect(x: 380, y: 160, width: 20, height: 20), .red)
            #expect(try room.picture().difference(from: board) > 100, "what is new shows")
            try room.paint(Rect(x: 9_000, y: 160, width: 4_000, height: 4_000), .red)
            let area = try #require(room.model.audienceArea)
            #expect(area.rect.encloses(try #require(room.model.contentBounds)))
            #expect(area == room.model.audienceArea && !area.isCut)
            await room.close()
        }

        @Test func lockingTheBoardBlanksItsPicture() async throws {
            let room = try await Classroom()
            let (model, id) = (room.model, try room.editor.board.id)
            model.showAudience(.held)
            try await model.encryptForTest(id)
            #expect(model.controller != nil && model.audience.mode == .held)
            #expect(try room.isDark(), "nor does what the presenter has open show instead")
            model.showAudience(.following)
            #expect(try room.isRed(160, 90))

            // Its owner may hold it, but only while it is open.
            model.showAudience(.held)
            await model.refresh()
            #expect(try room.isRed(160, 90))
            await model.closeIfLocked()
            #expect(try room.isDark() && model.audience.isBlank)
            await room.close()
        }

        @Test func deletingTheBoardBlanksItsPicture() async throws {
            let room = try await Classroom()
            let (model, id) = (room.model, try room.editor.board.id)
            model.showAudience(.held)
            await model.newBoard()
            #expect(try room.isRed(160, 90))
            await model.delete(id)
            #expect(try room.isDark() && model.controller != nil)
            await room.close()
        }

        @Test func theChoiceIsFoundBySearchOnceThereIsAScreen() async throws {
            let room = try await Classroom()
            let model = room.model
            let board = BoardContext(
                model: model, controller: try room.controller, assistant: AssistantSession(), panels: BoardPanels())
            func hold() throws -> MenuCommand {
                try #require(
                    FoundCommand.matching("freeze projector", on: board).first { $0.title == "Second Screen: Hold" }
                )
                .command
            }
            #expect(try !hold().isEnabled)
            model.audience.toggle(for: model)
            try #require(try hold().isEnabled)
            try hold().run()
            #expect(model.audience.mode == .held)
            // The same key lets go.
            try hold().run()
            #expect(model.audience.mode == .following)
            try hold().run()
            // Closing the window ends it.
            model.audience.toggle(for: model)
            #expect(model.audience.mode == .following)
            #expect(try !hold().isEnabled)
            await room.close()
        }

        @Test func theBarSaysWhatIsOnAndOneTapFollowsAgain() async throws {
            let screen = try await Screen { model, _ in AudienceBar(model: model) }
            let model = screen.model
            #expect(!screen.shows("audience-held"))
            model.audience.toggle(for: model)
            try await screen.control("audience-held").press()
            #expect(model.audience.mode == .held)
            // The picture is still up, so the way back must be too.
            await model.close()
            try await screen.control("audience-following").press()
            #expect(model.audience.mode == .following)
            try await eventually("there is nothing left to choose") { !screen.shows("audience-held") }
            model.audience.toggle(for: model)
            await screen.close()
        }
    }
#endif
