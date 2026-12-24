#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// The app with its outline open, worked by keys alone.
    @MainActor
    private struct Desk {
        let app: Harness
        let canvas: CanvasNSView
        let editor: Editor
        let keys: Keyboard

        init(root: URL) async throws {
            app = try Harness(root: root)
            await app.model.newBoard()
            canvas = try await app.canvas()
            editor = try #require(app.model.editor)
            keys = Keyboard(window: app.window)
            let (window, view) = (app.window, canvas)
            try await app.until("the canvas has the keys") { window.firstResponder === view }
        }

        var chosen: String? { editor.selectedItems.count == 1 ? editor.selectedItems.first?.text : nil }
        var isInList: Bool { app.window.firstResponder.map { "\(type(of: $0))".contains("List") } ?? false }
        var frames: [UUID] { editor.outline.siblings(in: nil) }

        func names(in parent: UUID?) -> [String] { editor.outline.siblings(in: parent).map(editor.outline.name) }

        func openOutline() async throws {
            try await keys.shortcut("o", .option)
            try await app.until("the list has the keys") { isInList }
        }

        /// Adds something, and types its name once the field for it is there.
        func add(_ name: String, with letter: String) async throws {
            try await keys.shortcut(letter, .option)
            try await app.until("there is a field for \(name)") { app.window.firstResponder is NSTextView }
            try keys.type(name)
            try keys.press(.carriageReturn)
            try await app.until("\(name) is on the board, and the list has the keys") { chosen == name && isInList }
        }

        /// Goes to a row with the arrow keys.
        func go(to name: String) async throws {
            let outline = editor.outline
            let rows = outline.rows.filter { $0.kind != .line }.map { outline.name(of: $0.id) }
            let target = try #require(rows.firstIndex(of: name))
            while let here = chosen.flatMap(rows.firstIndex), here != target {
                try keys.press(here < target ? .downArrow : .upArrow)
                try await app.until("the row has changed") { chosen != rows[here] }
            }
            #expect(chosen == name)
        }

        /// Chooses something by name in the sheet a shortcut opens.
        func choose(_ name: String, after letter: String, _ flags: NSEvent.ModifierFlags) async throws {
            try await keys.shortcut(letter, flags)
            try await app.until("the picker can be typed in") {
                app.window.attachedSheet?.firstResponder is NSTextView
            }
            let sheet = Keyboard(window: try #require(app.window.attachedSheet))
            try sheet.type(name)
            try sheet.press(.carriageReturn)
            try await app.until("the picker has gone") { app.window.attachedSheet == nil }
        }

        /// Three frames with ten notes.
        func build() async throws {
            for (frame, notes) in Self.plan {
                try await add(frame, with: "f")
                for note in notes { try await add(note, with: "n") }
            }
        }

        static let plan = [
            ("Start", ["Idea", "Budget", "Approval"]), ("Middle", ["Design", "Build", "Test", "Fix"]),
            ("End", ["Launch", "Party", "Review"]),
        ]
    }

    @MainActor @Suite(.oneWindow, .serialized)
    final class OutlineWindowTests {
        private let root = temporaryRoot()

        deinit { try? FileManager.default.removeItem(at: root) }

        private static func field(_ prompt: String, in view: NSView?) -> NSView? {
            guard let view else { return nil }
            if let field = view as? NSTextField, field.placeholderString == prompt { return field }
            return view.subviews.lazy.compactMap { field(prompt, in: $0) }.first
        }

        @Test func aBoardIsMadeAndReorderedByKeyboardAlone() async throws {
            let desk = try await Desk(root: root)
            let (editor, keys) = (desk.editor, desk.keys)
            try await desk.openOutline()
            try await desk.build()
            #expect(desk.names(in: nil) == Desk.plan.map(\.0))
            #expect(desk.frames.map(desk.names) == Desk.plan.map(\.1))
            for (from, to) in [("Idea", "Budget"), ("Budget", "Approval"), ("Approval", "Design"), ("Fix", "Launch")] {
                try await desk.go(to: from)
                try await desk.choose(to, after: "l", .option)
                #expect(editor.outline.connections(of: editor.selection.first ?? UUID()).contains("leads to \(to)"))
            }

            // Every item and line once, in the list and for VoiceOver.
            desk.app.model.zoomToFit()
            let shown = try #require(desk.canvas.accessibilityChildren() as? [CanvasItemElement])
            #expect(shown.map(\.id) == editor.outline.rows.map(\.id) && shown.count == 3 + 10 + 4)
            #expect(Set(shown.map(\.id)) == Set(editor.board.items.map(\.id)))

            try await desk.go(to: "Approval")
            let before = editor.board
            for (arrow, order) in [
                (NSEvent.SpecialKey.upArrow, ["Idea", "Approval", "Budget"]),
                (.upArrow, ["Approval", "Idea", "Budget"]), (.downArrow, ["Idea", "Approval", "Budget"]),
            ] {
                try await keys.shortcut(arrow, .option)
                #expect(desk.names(in: desk.frames[0]) == order)
            }
            for _ in 0..<3 {
                let steps = editor.revision
                try await keys.shortcut("z", [])
                #expect(editor.revision == steps + 1)
            }
            #expect(editor.board == before, "each step is undone by itself")

            try await desk.go(to: "Approval")
            try await desk.choose("End", after: "m", .shift)
            #expect(desk.names(in: desk.frames[2]) == ["Launch", "Party", "Review", "Approval"])
            #expect(desk.names(in: desk.frames[0]) == ["Idea", "Budget"])
            try keys.press(.delete)
            #expect(desk.names(in: desk.frames[2]) == ["Launch", "Party", "Review"])
            await desk.app.close()
        }

        @Test func theBoardItselfIsWorkedByKeyboard() async throws {
            let desk = try await Desk(root: root)
            let (editor, keys, window) = (desk.editor, desk.keys, desk.app.window)
            try await desk.openOutline()
            for note in ["one", "two", "three"] { try await desk.add(note, with: "n") }
            try await desk.go(to: "one")
            try await desk.choose("three", after: "l", .option)
            try keys.escape()
            try await desk.app.until("the canvas has the keys") { window.firstResponder === desk.canvas }

            try keys.press(.rightArrow)
            #expect(desk.chosen == "two")
            try keys.press(.leftArrow)
            #expect(desk.chosen == "one")
            try keys.type("j")
            #expect(desk.chosen == "three")
            try keys.type("J")
            #expect(desk.chosen == "one")
            let place = try #require(editor.selectionFrame)
            try await desk.app.press(.downArrow, .shift)
            #expect(editor.selectionFrame == place.offsetBy(Point(x: 0, y: 10)))

            // Return opens it for typing, and Escape goes back to the board.
            try keys.press(.carriageReturn)
            try await desk.app.until("it can be typed in") { window.firstResponder is RichTextNSView }
            try keys.type("s")
            try keys.escape()
            try await desk.app.until("the canvas has the keys again") { window.firstResponder === desk.canvas }
            #expect(desk.chosen == "ones")

            // Found by its words in the outline, and gone to from there.
            desk.app.model.controller?.viewport.pan(by: Point(x: -9_000, y: 0))
            let search = try #require(Self.field("Search Outline", in: window.contentView))
            window.makeFirstResponder(search)
            try keys.type("two")
            try keys.press(.carriageReturn)
            try await desk.app.until("the list has the keys") { desk.isInList }
            #expect(desk.chosen == "two")
            let box = try #require(editor.selectionFrame)
            #expect(desk.app.model.visibleRect?.encloses(box) == true)
            try keys.escape()
            try await desk.app.until("the canvas has the keys again") { window.firstResponder === desk.canvas }

            // What is far away comes into sight.
            let far = editor.insert(
                .sticky(Sticky(frame: Rect(x: 9_000, y: place.y, width: 100, height: 100), text: "far")), select: false)
            for _ in 0..<3 { try keys.press(.rightArrow) }
            #expect(editor.selection == [far])
            #expect(desk.app.model.visibleRect?.encloses(Rect(x: 9_000, y: place.y, width: 100, height: 100)) == true)
            await desk.app.close()
        }
    }
#endif
