#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct TableWindowTests {
        private func inspector() async throws -> Screen {
            try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
        }

        private func table(_ id: UUID, in editor: Editor) throws -> AnyColourCore.Table {
            guard case .table(let table) = editor.item(id)?.content else { throw CancellationError() }
            return table
        }

        @Test func cellControlsChangeOnlyTheCellTapped() async throws {
            let screen = try await inspector()
            let editor = screen.editor
            let id = editor.insert(
                .table(Table(frame: Rect(x: 0, y: 0, width: 200, height: 100), rows: 2, columns: 2)))
            let controller = try #require(screen.model.controller)
            controller.pointerDown(at: Point(x: 150, y: 75), time: 0)
            controller.pointerUp(at: Point(x: 150, y: 75), time: 0.1)
            try await screen.control("Cell Color-Green").press()
            #expect(try [0, 1, 2, 3].map { try table(id, in: editor).fill(ofCell: $0) } == [nil, nil, nil, .green])
            try await screen.control("cellBold").press()
            #expect(try table(id, in: editor).textStyle(ofCell: 3).bold && !table(id, in: editor).textStyle.bold)
            try await screen.expect("columnWidth", shows: "100 pt")
            try await screen.control("columnWidth").step(up: true)
            try await screen.expect("columnWidth", shows: "110 pt")
            try await screen.control("insertRowBelow").press()
            #expect(try table(id, in: editor).rows == 3 && table(id, in: editor).fill(ofCell: 3) == .green)
            await screen.close()
        }

        @Test func anItemInACellCanBeTakenOutWithoutDragging() async throws {
            let screen = try await inspector()
            let editor = screen.editor
            let id = editor.insert(
                .table(Table(frame: Rect(x: 0, y: 0, width: 200, height: 100), rows: 2, columns: 2)))
            let note = editor.insert(.sticky(Sticky(frame: Rect(x: 400, y: 0, width: 30, height: 30))))
            editor.put(in: CellAnchor(table: id, row: 0, column: 0))
            let place = editor.item(note)?.frame
            try await screen.control("takeOutOfCell").press()
            #expect(editor.item(note)?.meta.cell == nil && editor.item(note)?.frame == place)
            await screen.close()
        }

        @Test func droppingANoteOnACellInTheRealWindow() async throws {
            let app = try Harness(root: temporaryRoot())
            await app.model.newBoard()
            let editor = try #require(app.model.editor)
            let controller = try #require(app.model.controller)
            _ = try await app.canvas()
            controller.viewport = Viewport()
            let id = editor.insert(
                .table(Table(frame: Rect(x: 100, y: 100, width: 200, height: 100), rows: 1, columns: 2)))
            let note = editor.insert(
                .sticky(Sticky(frame: Rect(x: 500, y: 300, width: 160, height: 160), color: .red)))
            editor.selection = []
            try await app.drag([(580, 380), (400, 200), (250, 150)], clicks: 1)
            #expect(editor.item(note)?.meta.cell == CellAnchor(table: id, row: 0, column: 1))
            #expect(try table(id, in: editor).frame.height > 160)
            // The cell to the left is still white; the note is drawn over the table.
            #expect(try await app.pixel(150, 150).redComponent > 0.95)
            let centre = try #require(editor.item(note)?.frame.center)
            #expect(try await app.pixel(centre.x, centre.y).greenComponent < 0.6)
            await app.close()
        }

        @Test func theCellADraggedItemWouldDropIntoIsOutlined() async throws {
            let app = try Harness(root: temporaryRoot())
            await app.model.newBoard()
            let editor = try #require(app.model.editor)
            _ = try await app.canvas()
            try #require(app.model.controller).viewport = Viewport()
            editor.insert(.table(Table(frame: Rect(x: 100, y: 100, width: 200, height: 100), rows: 1, columns: 2)))
            editor.insert(.sticky(Sticky(frame: Rect(x: 500, y: 300, width: 160, height: 160), color: .red)))
            editor.selection = []
            try await app.mouse(.leftMouseDown, 580, 380)
            try await app.mouse(.leftMouseDragged, 400, 300)
            #expect(try await app.pixel(200, 185).blueComponent < 0.8, "only the thin grey rule so far")
            try await app.mouse(.leftMouseDragged, 250, 150)
            // Drawn over the red note, which covers the cell.
            let edge = try await app.pixel(200, 185)
            #expect(edge.blueComponent > 0.7 && edge.redComponent < 0.6)
            try await app.mouse(.leftMouseUp, 250, 150)
            await app.close()
        }

        @Test func savedTextStylesAreThereForOtherBoardsAndLaterLaunches() throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let first = try AppModel(root: root)
            first.saveTextStyle(TextStyle(size: 51, italic: true), as: "Shout")
            let second = try AppModel(root: root)
            #expect(second.textStyles.saved.map(\.name) == ["Shout"])
            #expect(second.textStyles.saved.first?.style.size == 51)
            second.deleteTextStyle(try #require(second.textStyles.saved.first?.id))
            #expect(try AppModel(root: root).textStyles.saved.isEmpty)
            try Data("nonsense".utf8).write(to: root.appending(path: "textStyles.json"))
            #expect(try AppModel(root: root).textStyles.saved.isEmpty)
        }

        @Test func theTextStyleMenuNamesTheStyleInUse() async throws {
            let screen = try await inspector()
            screen.editor.insert(
                .text(TextBox(frame: Rect(x: 0, y: 0, width: 90, height: 30), style: TextStyle(size: 34, bold: true))))
            try await screen.expect("textStyle", shows: "Title")
            screen.editor.setTextStyle { $0.size = 35 }
            try await screen.expect("textStyle", shows: "Custom")
            await screen.close()
        }
    }
#endif
