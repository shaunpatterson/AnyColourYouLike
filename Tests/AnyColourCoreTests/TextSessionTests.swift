import Foundation
import Testing

@testable import AnyColourCore

/// A board with one item, being typed into.
private struct Typing {
    let controller = CanvasController(editor: Editor(board: Board(title: "b")))
    let id: UUID
    let session: TextSession

    init(_ text: String, list: TextLine.List = .plain) throws {
        let frame = Rect(x: 0, y: 0, width: 200, height: 200)
        id = controller.editor.insert(.sticky(Sticky(frame: frame, text: text)))
        controller.setList(list)
        controller.editingItem = id
        session = try #require(controller.typing)
    }

    var text: RichText { session.content }

    /// Puts letters in where the cursor is, as a text view does.
    func type(_ new: String) {
        var text = text
        let place = session.selection.clamped(to: 0..<text.length)
        text.replace(place, with: new, format: nil)
        session.edited(text.text, caret: place.lowerBound + new.utf16.count)
    }

    func select(_ range: Range<Int>) { session.select(range, in: text.text) }
}

@Suite
struct TextSessionTests {
    /// The same commands reach the words being typed, or else the items selected.
    @Test(arguments: [true, false])
    func listsIndentsAndLinksApplyWhileTypingAndAfterwards(typing isTyping: Bool) throws {
        let typing = try Typing("one\nsee example.com")
        let controller = typing.controller
        typing.select(8..<19)
        #expect(typing.session.setLink("example.com") && controller.textLinks == ["https://example.com"])
        if !isTyping { controller.editingItem = nil } else { typing.select(0..<19) }
        controller.setList(.bullet)
        controller.indentText(by: 1)
        controller.setTextStyle { $0.italic = true }
        let text = try #require(controller.editor.item(typing.id)?.content.richText)
        #expect(text.lists == [.bullet, .bullet] && (0..<2).allSatisfy { text.line($0).level == 1 })
        #expect(text.words(where: \.italic).joined() == "one\nsee example.com")
        #expect(controller.textLinks == ["https://example.com"])
        if !isTyping {
            controller.editor.selectAll()
            controller.editor.insert(.ink([pen([.zero])]))
            #expect(controller.textLinks.isEmpty)
        }
    }

    @Test func aWholeSessionOfTypingAndFormattingIsOneUndoStep() throws {
        let typing = try Typing("start")
        typing.type(" one")
        typing.select(6..<9)
        typing.controller.setTextStyle { $0.bold = true }
        #expect(typing.session.setLink("example.com"))
        typing.controller.editingItem = nil
        #expect(typing.controller.typing == nil && typing.text.bold == ["one"])
        #expect(typing.text.links(in: 6..<9) == ["https://example.com"])
        typing.controller.editor.undo()
        #expect(typing.text.text == "start" && typing.text.formatting == nil)
        typing.controller.editor.redo()
        #expect(typing.text.text == "start one" && typing.text.bold == ["one"])
    }

    @Test func undoInTheMiddleOfTypingKeepsLaterTypingInOneStep() throws {
        let typing = try Typing("start")
        typing.type("a")
        typing.controller.editor.undo()
        #expect(typing.text.text == "start")
        typing.type("b")
        typing.type("c")
        typing.controller.editingItem = nil
        #expect(typing.text.text == "startbc")
        typing.controller.editor.undo()
        #expect(typing.text.text == "start")
    }

    @Test func boldChosenWithNothingSelectedIsForWhatIsTypedNext() throws {
        let typing = try Typing("a")
        typing.session.restyle { $0.bold = true }
        #expect(typing.text.bold.isEmpty && typing.session.styles.map(\.bold) == [true])
        // The text view reports the cursor before it reports the letter.
        typing.session.select(2..<2, in: "ab")
        typing.session.edited("ab", caret: 2)
        typing.type("c")
        #expect(typing.text.bold == ["bc"])
        typing.session.restyle { $0.bold = false }
        typing.type("d")
        #expect(typing.text.bold == ["bc"])
        typing.session.restyle { $0.italic = true }
        typing.select(0..<0)
        #expect(typing.session.styles.map(\.italic) == [false], "moving away forgets the choice")
    }

    @Test func returnCarriesAListOnAndThenEndsIt() throws {
        let typing = try Typing("milk", list: .checklist)
        #expect(!typing.session.returnKey())
        typing.type("\n")
        #expect(typing.text.lists == [.checklist, .checklist])
        typing.session.indent(by: 1)
        #expect(typing.session.returnKey() && typing.text.line(1).level == 0, "first back out")
        #expect(typing.session.returnKey() && typing.text.lists == [.checklist, .plain])
        #expect(!typing.session.returnKey() && typing.text.text == "milk\n")
    }

    @Test func deleteAtTheStartOfALineTakesItsMarkerFirst() throws {
        let typing = try Typing("a\nb", list: .bullet)
        #expect(!typing.session.deleteKey())
        typing.select(2..<2)
        #expect(typing.session.deleteKey() && typing.text.lists == [.bullet, .plain] && typing.text.text == "a\nb")
        #expect(!typing.session.deleteKey())
    }

    @Test func tabMovesListLinesAndIsACharacterElsewhere() throws {
        let list = try Typing("a\nb", list: .numbered)
        #expect(list.session.tabKey(back: false) && list.text.numbers == [1, 1])
        #expect(list.session.tabKey(back: true) && list.text.numbers == [1, 2])
        #expect(try !Typing("a").session.tabKey(back: false))
    }

    @Test func linksAreWebAddressesOnly() throws {
        let typing = try Typing("here")
        #expect(!typing.session.canLink)
        typing.select(0..<4)
        #expect(typing.session.canLink && !typing.session.setLink("javascript:alert(1)"))
        #expect(!typing.session.setLink("https://a.example/" + String(repeating: "x", count: 3_000)))
        #expect(typing.text.formatting == nil && typing.session.setLink(" a.example "))
        // With only the cursor in it, the whole link is changed.
        typing.select(2..<2)
        #expect(typing.session.links == ["https://a.example"] && typing.session.setLink(""))
        #expect(typing.text.formatting == nil)
    }

    @Test func wordsFromAnotherDeviceDoNotStrandTheCursor() throws {
        let typing = try Typing("a long sentence")
        typing.select(10..<15)
        typing.controller.editor.setText("no", of: typing.id)
        typing.session.restyle { $0.bold = true }
        typing.type("w")
        #expect(typing.text.text == "now")
        typing.controller.editor.delete()
        typing.session.edited("gone", caret: 4)
        #expect(typing.controller.editor.board.items.isEmpty)
    }

    @Test func pressingTheCanvasEndsTypingBeforeADragBegins() throws {
        let typing = try Typing("a")
        typing.type("b")
        typing.controller.pointerDown(at: Point(x: 100, y: 100), time: 0)
        typing.controller.pointerMoved(to: Point(x: 150, y: 100), time: 0.1)
        typing.controller.pointerUp(at: Point(x: 150, y: 100), time: 0.2)
        let editor = typing.controller.editor
        editor.undo()
        #expect(editor.item(typing.id)?.frame.x == 0 && typing.text.text == "ab", "the drag is its own step")
        editor.undo()
        #expect(typing.text.text == "a")
    }
}

@Suite
struct TickingTests {
    /// Two checklist lines whose boxes are 20 by 20 at the left, one under the other.
    private func board(locked: Bool = false, tool: Tool = .select) throws -> (CanvasController, UUID) {
        let typing = try Typing("milk\neggs", list: .checklist)
        typing.controller.editingItem = nil
        let controller = typing.controller
        controller.editor.selection = []
        controller.checkBoxFinder = { _, p, _ in p.x < 20 ? Int(p.y / 20) : nil }
        if locked {
            controller.editor.selectAll()
            controller.editor.setLocked(true)
            controller.editor.selection = []
        }
        controller.tool = tool
        return (controller, typing.id)
    }

    private func tap(_ controller: CanvasController, _ x: Double, _ y: Double) {
        controller.pointerDown(at: Point(x: x, y: y), time: 0)
        controller.pointerUp(at: Point(x: x, y: y), time: 0.1)
    }

    private func checks(_ controller: CanvasController, _ id: UUID) -> [Bool] {
        controller.editor.item(id)?.content.richText?.checks ?? []
    }

    @Test func aTapTicksOnlyThatLineWithoutEditingAndCanBeUndone() throws {
        let (controller, id) = try board()
        tap(controller, 10, 30)
        #expect(checks(controller, id) == [false, true])
        #expect(controller.editingItem == nil && controller.editor.selection.isEmpty && !controller.isDragging)
        tap(controller, 10, 10)
        #expect(checks(controller, id) == [true, true])
        controller.editor.undo()
        #expect(checks(controller, id) == [false, true])
        tap(controller, 10, 30)
        #expect(checks(controller, id) == [false, false])
        tap(controller, 100, 30)
        #expect(checks(controller, id) == [false, false] && controller.editor.selection == [id])
    }

    @Test func aDragFromABoxMovesTheItemInstead() throws {
        let (controller, id) = try board()
        controller.pointerDown(at: Point(x: 10, y: 10), time: 0)
        controller.pointerMoved(to: Point(x: 12, y: 10), time: 0.1)
        controller.pointerMoved(to: Point(x: 60, y: 10), time: 0.2)
        controller.pointerUp(at: Point(x: 60, y: 10), time: 0.3)
        #expect(checks(controller, id) == [false, false] && controller.editor.item(id)?.frame.x == 50)
    }

    /// Whether the pointer moved is judged on screen, as is how near a box counts as on it.
    @Test(arguments: [0.25, 4])
    func aShakyTapStillTicksAtAnyZoom(zoom: Double) throws {
        let (controller, id) = try board()
        controller.viewport.zoom = zoom
        var reach = 0.0
        controller.checkBoxFinder = { _, _, near in
            reach = near
            return 0
        }
        let start = Point(x: 100 * zoom, y: 100 * zoom)
        controller.pointerDown(at: start, time: 0)
        controller.pointerMoved(to: start + Point(x: 3, y: 0), time: 0.1)
        controller.pointerUp(at: start + Point(x: 3, y: 0), time: 0.2)
        #expect(checks(controller, id) == [true, false] && reach * zoom == 22)
        controller.pointerDown(at: start, time: 1)
        controller.pointerMoved(to: start + Point(x: 9, y: 0), time: 1.1)
        controller.pointerUp(at: start + Point(x: 9, y: 0), time: 1.2)
        #expect(checks(controller, id) == [true, false] && controller.editor.item(id)?.frame.x == 9 / zoom)
    }

    @Test func doubleClicksPinchesAndLockedItemsDoNotTick() throws {
        let (controller, id) = try board()
        tap(controller, 10, 10)
        controller.doubleClick(at: Point(x: 10, y: 10))
        controller.pointerUp(at: Point(x: 10, y: 10), time: 0.2)
        #expect(checks(controller, id) == [true, false] && controller.editingItem == nil)
        controller.pointerDown(at: Point(x: 10, y: 10), time: 1)
        controller.cancelTouch()
        controller.pointerUp(at: Point(x: 10, y: 10), time: 1.1)
        #expect(checks(controller, id) == [true, false])
        let (locked, other) = try board(locked: true)
        tap(locked, 10, 10)
        #expect(checks(locked, other) == [false, false])
        let (erasing, third) = try board(tool: .eraser)
        tap(erasing, 10, 10)
        #expect(checks(erasing, third) == [false, false])
    }

    @Test func aTapOfThePencilTicksToo() throws {
        let (controller, id) = try board(tool: .hand)
        let dot = StrokePoint(
            x: 10, y: 30, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
        let stroke = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: [dot])
        controller.finishPencil(stroke, heldStill: false)
        #expect(checks(controller, id) == [false, true] && controller.editor.board.items.count == 1)
    }
}
