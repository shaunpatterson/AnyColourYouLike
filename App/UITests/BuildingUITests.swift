import XCTest

/// Tables, formatted text, lines and handwriting, by touch.
@MainActor
final class BuildingUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func addNote(_ text: String, at x: Double, _ y: Double) {
        tap("tool-Sticky Note")
        point(x, y).tap()
        tap("textEditor")
        app.typeText(text)
        tap("textDone")
    }

    /// A note dragged onto a cell belongs to the table from then on.
    func testANoteDroppedOnACellGoesWithTheTable() {
        tap("emptyNewBoard")
        tap("insert")
        button("Table")
        addNote("Egg", at: 0.15, 0.3)
        expectCanvas("2 items: Egg")
        drag(from: (0.15, 0.3), to: (0.5, 0.45))
        keep("note-in-cell")
        tap("format")
        reveal("takeOutOfCell")
        tap("format")

        // Its table is picked by a cell the note does not cover, and takes the note along.
        point(0.5, 0.95).tap()
        point(0.36, 0.42).tap()
        tap("format")
        reveal("Cell Color-Green")
        tap("Cell Color-Green")
        keep("cell-color")
        tap("format")
        tap("quickDelete")
        expectCanvas("0 items")
    }

    func testFormattingAWordAndTickingAChecklist() {
        tap("emptyNewBoard")
        tap("tool-Sticky Note")
        point(0.4, 0.3).tap()
        let editor = element("textEditor")
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        tap("format-Bold")
        editor.typeText("Milk")
        tap("format-Bold")
        editor.typeText(" and eggs")
        keep("typing-bold")
        tap("format-List")
        button("Checklist")
        keep("typing-checklist")
        tap("textDone")
        expectCanvas("1 item: Milk and eggs")
        keep("checklist")
        // The typing, however much, and then the note.
        tap("undo")
        expectCanvas("1 item")
        tap("undo")
        expectCanvas("0 items")
    }

    /// Letting go of a line over empty canvas offers something for its end.
    func testALineToNowhereOffersAShape() {
        tap("emptyNewBoard")
        tap("tool-Rectangle")
        drag(from: (0.15, 0.3), to: (0.3, 0.5))
        tap("tool-Arrow")
        drag(from: (0.22, 0.4), to: (0.6, 0.4))
        XCTAssertTrue(element("connected-Sticky Note").waitForExistence(timeout: 10))
        keep("connected-items")
        tap("connected-Sticky Note")
        tap("textEditor")
        app.typeText("Next")
        tap("textDone")
        expectCanvas("3 items: Next")
        keep("connected-note")
        tap("undo")
        tap("undo")
        expectCanvas("1 item")
    }

    /// Taking the frame away leaves the note that was put in it.
    func testANoteInAFrameOutlivesTheFrame() {
        tap("emptyNewBoard")
        tap("tool-Frame")
        drag(from: (0.3, 0.3), to: (0.7, 0.7))
        expectCanvas("1 item: Frame 1")
        tap("tool-Sticky Note")
        point(0.5, 0.5).tap()
        tap("textEditor")
        app.typeText("Buy paint")
        tap("textDone")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '2 items' AND value CONTAINS 'Buy paint'"))
        keep("frame-note")
        tap("tool-Select")
        // The edge of the frame, away from the note.
        point(0.3, 0.6).tap()
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText("remove frame\n")
        expectCanvas("1 item: Buy paint")
    }

    func testACoverHidesAnAnswerUntilItIsTapped() {
        tap("emptyNewBoard")
        tap("tool-Sticky Note")
        point(0.5, 0.4).tap()
        tap("textEditor")
        app.typeText("Paris")
        tap("textDone")
        expectCanvas("1 item: Paris")
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText("hide answer\n")
        expectCanvas("2 items")
        // Away from the new cover, which is selected, and then on it.
        point(0.1, 0.8).tap()
        point(0.5, 0.45).tap()
        expectCanvas("2 items: Paris")
        keep("cover-open")
        point(0.5, 0.45).tap()
        expectCanvas("2 items")
        keep("cover-closed")
    }

    func testReadingViewHasNoToolsAndChangesNothing() {
        tap("emptyNewBoard")
        tap("tool-Rectangle")
        drag(from: (0.3, 0.3), to: (0.6, 0.6))
        expectCanvas("1 item")
        tap("more")
        reveal("readingView")
        tap("readingView")
        XCTAssertTrue(element("stopReading").waitForExistence(timeout: 10))
        XCTAssertFalse(element("tool-Draw").exists)
        drag(from: (0.45, 0.45), to: (0.7, 0.7))
        keep("reading")
        expectCanvas("1 item")
        tap("stopReading")
        XCTAssertTrue(element("tool-Draw").waitForExistence(timeout: 10))
        // The drag scrolled the board and did not move the shape.
        XCTAssertTrue(element("undo").isEnabled)
        tap("undo")
        expectCanvas("0 items")
    }

    func testATypedSizeInTheBoardsOwnUnits() {
        tap("emptyNewBoard")
        tap("tool-Rectangle")
        drag(from: (0.2, 0.3), to: (0.4, 0.5))
        point(0.6, 0.8).tap()
        tap("format")
        reveal("boardUnits")
        tap("boardUnits")
        button("Centimeters (cm)")
        point(0.3, 0.4).tap()
        reveal("size-Width")
        let width = element("size-Width")
        width.tap()
        width.typeText(XCUIKeyboardKey.delete.rawValue + String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12))
        width.typeText("50 mm\n")
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '5 cm'"), object: width)
        XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: 10), .completed, "\(String(describing: width.value))")
        keep("scale")
    }

    /// Someone who knows what they want, but not where it is.
    func testFindingAToolByAnEverydayWord() {
        tap("emptyNewBoard")
        tap("more")
        tap("findTool")
        let field = element("toolField")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.typeText("spreadsheet")
        XCTAssertTrue(element("foundTool").waitForExistence(timeout: 10))
        keep("finder")
        field.typeText("\n")
        expectCanvas("1 item")
        XCTAssertFalse(element("toolField").exists)
    }

    /// The pen kept is the one the system palette has in hand, and one touch brings it back.
    func testAFavoritePenComesBackAsItWas() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        tap("addFavoritePen")
        let kept = element("favoritePen")
        XCTAssertTrue(kept.waitForExistence(timeout: 10))
        XCTAssertTrue(kept.label.hasPrefix("Black Pen"), kept.label)
        XCTAssertTrue(kept.isSelected)
        keep("pens-kept")
        // Another pen from the palette, which the shelf has to notice.
        button("Marker")
        let other = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == false"), object: kept)
        XCTAssertEqual(XCTWaiter.wait(for: [other], timeout: 10), .completed, "the palette was not heard")
        tap("addFavoritePen")
        keep("pens-two")
        kept.tap()
        XCTAssertTrue(kept.isSelected)
        drag(from: (0.3, 0.3), to: (0.6, 0.4))
        keep("pens-drawn")
        expectCanvas("1 item")
    }

    func testNeateningShowsItsBarAndCanBeCancelled() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        // Three wobbly "l"s, "i"s and "n"s: enough strokes in a row to be taken for writing.
        for i in 0..<9 {
            let (x, wobble) = (0.2 + 0.035 * Double(i), i.isMultiple(of: 2) ? 0.0 : 0.02)
            drag(from: (x, 0.3 + wobble), to: (x + 0.004, 0.38 + wobble))
        }
        tap("tool-Select")
        drag(from: (0.12, 0.2), to: (0.6, 0.5))
        tap("format")
        reveal("neatenHandwriting")
        tap("neatenHandwriting")
        XCTAssertTrue(element("neatenDone").waitForExistence(timeout: 10))
        keep("neaten")
        tap("neatenDone")
        XCTAssertFalse(element("neatenDone").waitForExistence(timeout: 2))
    }
}
