import XCTest

/// The To Do list and the dates on checklists, by touch.
@MainActor
final class ToDoUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func addChecklist(_ words: String) {
        tap("tool-Sticky Note")
        point(0.5, 0.4).tap()
        tap("textEditor")
        app.typeText(words)
        tap("format-List")
        button("Checklist")
    }

    /// Opens the list the way somebody would who does not know where it is.
    private func findToDo() {
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText("to do")
        let found = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'To Do'")).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10))
        found.tap()
    }

    func testALineDueTodayIsTickedInTheListAndOnTheBoard() {
        tap("emptyNewBoard")
        addChecklist("Milk")
        tap("format-List")
        button("Due Today")
        keep("due-typing")
        tap("textDone")
        keep("due-board")
        findToDo()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 10))
        keep("todo-beside-board")
        tap("tick-Milk")
        XCTAssertTrue(app.buttons["Uncheck Milk"].waitForExistence(timeout: 10))
        tap("toDo-Milk")
        keep("due-ticked")
        tap("undo")
        findToDo()
        XCTAssertTrue(app.buttons["Check Milk"].waitForExistence(timeout: 10))
    }

    /// A finger held on a box opens its menu, and lifting it ticks nothing.
    func testHoldingABoxAsksWhenItIsDue() {
        tap("emptyNewBoard")
        addChecklist("Milk")
        tap("textDone")
        // The box is at the top left corner of the note, which is 200 points wide.
        let box = point(0.5, 0.4).withOffset(CGVector(dx: -85, dy: -82))
        box.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Choose Due Date…"].waitForExistence(timeout: 10))
        keep("box-menu")
        button("Choose Due Date…")
        XCTAssertTrue(element("dueDone").waitForExistence(timeout: 10))
        keep("due-sheet")
        tap("dueDone")
        findToDo()
        XCTAssertTrue(app.buttons["Check Milk"].waitForExistence(timeout: 10), "lifting the finger has not ticked it")
    }

    func testTheDateGoesOnTheBoard() {
        tap("emptyNewBoard")
        tap("insert")
        button("Insert Date")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item: ' AND value CONTAINS '20'"))
        keep("insert-date")
    }
}
