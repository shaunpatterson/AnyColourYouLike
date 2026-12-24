#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// A picture of `text`, in black on white.
    @MainActor
    private func sign(_ text: String) throws -> Data {
        let frame = Rect(x: 0, y: 0, width: 400, height: 100)
        let box = TextBox(frame: frame, text: text, style: TextStyle(size: 48, bold: true))
        return try Exporter.png(Board(title: "", items: [Item(content: .text(box))]), rect: frame)
    }

    @MainActor
    struct PictureTextTests {
        private final class Counter { var readings = 0 }

        private func model(at root: URL) throws -> (AppModel, Counter) {
            let model = try AppModel(root: root)
            let counter = Counter()
            model.inkText.recognizePicture = { image in
                counter.readings += 1
                return try await Handwriting.recognize(image: image)
            }
            return (model, counter)
        }

        @Test func findMatchesWordsThatCanBeSeenInAPicture() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, counter) = try model(at: root)
            await model.newBoard()
            await model.insertFile(try sign("PLATFORM NINE"))
            let editor = try #require(model.editor)
            let id = try #require(editor.board.items.first?.id)
            #expect(model.find("nine").isEmpty, "not read yet")
            await model.readHandwriting()
            #expect(model.find("nine").map(\.id) == [id] && model.find("ten").isEmpty)

            editor.move(by: Point(x: 50, y: 0))
            await model.readHandwriting()
            #expect(counter.readings == 1)

            // The number is cropped away, so it is no longer there to be found.
            editor.crop(id, to: Rect(x: 0, y: 0, width: 0.68, height: 1))
            await model.readHandwriting()
            #expect(model.find("nine").isEmpty)
            await model.close()
        }

        @Test func librarySearchFindsPicturesButNotOnLockedBoards() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, counter) = try model(at: root)
            model.authenticate = { _ in true }
            await model.newBoard()
            let board = try #require(model.editor?.board.id)
            await model.insertFile(try sign("PLATFORM NINE"))
            await model.newBoard()
            func search(_ query: String) async -> [UUID] {
                model.query = query
                await model.refresh()
                await model.inkText.indexing?.value
                await model.refresh()
                return model.boards.map(\.id)
            }
            #expect(await search("platf") == [board])
            #expect(await search("platform") == [board] && counter.readings == 1)
            await model.setLocked(board, true)
            #expect(await search("platform").isEmpty)
            await model.close()
        }

        @Test func textFromAPictureLandsBelowItOrSaysThereIsNone() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, _) = try model(at: root)
            await model.newBoard()
            let editor = try #require(model.editor)
            await model.insertFile(try sign("PLATFORM NINE"))
            let picture = try #require(editor.selectedItems.first)
            await model.addTextFromPicture()
            let added = try #require(editor.selectedItems.first)
            #expect(added.text == "PLATFORM NINE" && added.frame.minY > picture.frame.maxY)
            editor.undo()
            #expect(editor.board.items.count == 1)

            // Only the part that shows is read.
            editor.crop(picture.id, to: Rect(x: 0, y: 0, width: 0.68, height: 1))
            editor.selection = [picture.id]
            await model.addTextFromPicture()
            #expect(editor.selectedItems.first?.text == "PLATFORM")
            editor.undo()

            await model.insertFile(try sign(""))
            await model.addTextFromPicture()
            #expect(editor.board.items.count == 2 && model.error == "No text was found in that picture.")
            await model.close()
        }
    }
#endif
