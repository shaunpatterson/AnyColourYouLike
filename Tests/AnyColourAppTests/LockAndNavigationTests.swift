#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct LockTests {
        @Test func aBoardLockedByAnEarlierVersionNeedsItsOwnerAndHidesItsContents() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            var allow = false
            var asked = 0
            model.authenticate = { _ in
                asked += 1
                return allow
            }
            await model.newBoard()
            let id = try #require(model.editor?.board.id)
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 80, height: 80), text: "salary")))
            await model.flush()

            try await model.library.setLocked(id, true)
            await model.refresh()
            await model.removeLock(id)
            #expect(model.boards.first?.locked == true && model.error != nil, "refused owner changes nothing")

            await model.closeIfLocked()
            #expect(model.editor == nil)
            allow = false
            await model.open(id)
            #expect(model.editor == nil)
            let info = try #require(model.boards.first)
            #expect(await model.thumbnail(for: info) == nil)
            model.query = "salary"
            await model.refresh()
            #expect(model.boards.isEmpty, "search does not read inside a locked board")

            model.query = ""
            allow = true
            await model.open(id)
            #expect(model.editor?.board.id == id)
            let before = asked
            await model.removeLock(id)
            await model.close()
            await model.open(id)
            #expect(asked == before + 1, "an unlocked board opens without asking")
        }

        @Test func theMinimapMovesTheViewAndContentBoundsFollowItems() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            #expect(model.contentBounds == nil)
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 1_000, y: 2_000, width: 100, height: 100))))
            #expect(model.contentBounds == Rect(x: 1_000, y: 2_000, width: 100, height: 100))
            model.centre(on: Point(x: 1_050, y: 2_050))
            let visible = try #require(model.visibleRect)
            #expect(abs(visible.midX - 1_050) < 0.001 && abs(visible.midY - 2_050) < 0.001)
        }
    }
#endif

#if canImport(AppKit)
    @MainActor
    struct HousekeepingTests {
        @Test func tagsAreFoundBySearchAndTheTrashCanBeEmptied() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let id = try #require(model.editor?.board.id)
            await model.setTags(id, from: "#work, Work  q3")
            #expect(model.boards.first?.tags == ["work", "q3"])
            model.query = "#q3"
            await model.refresh()
            #expect(model.boards.map(\.id) == [id])
            model.query = ""
            await model.delete(id)
            await model.emptyRecentlyDeleted()
            model.filter = .recentlyDeleted
            await model.refresh()
            #expect(model.boards.isEmpty)
        }

        @Test func notesAreAddedInAFreeSpotAndTheViewCanFitTheSelection() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            let note = Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "a", color: .green)
            controller.editor.insert(.sticky(note))
            controller.addNote(beside: note)
            controller.addNote(beside: note)
            let notes = controller.editor.board.items
            #expect(notes.map(\.frame.x) == [0, 120, 240] && notes.map(\.text) == ["a", "", ""])
            #expect(controller.editingItem == notes.last?.id)
            model.zoomToSelection()
            #expect(model.visibleRect?.contains(Point(x: 290, y: 50)) == true && controller.viewport.zoom > 1)
        }
    }
#endif
