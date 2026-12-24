import XCTest

/// Building a board from its outline, with taps alone and nothing dragged.
@MainActor
final class OutlineUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    /// Adds something from the outline and types its name.
    private func add(_ button: String, named name: String) {
        tap(button)
        XCTAssertTrue(element("outlineName").waitForExistence(timeout: 10))
        app.typeText(name)
        tap("outlineNameDone")
        XCTAssertTrue(row(name).waitForExistence(timeout: 10), "no row for \(name)")
    }

    private func row(_ name: String) -> XCUIElement { first("outlineRow", saying: name) }

    private func first(_ identifier: String, saying words: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", identifier, words)).firstMatch
    }

    private func expect(_ element: XCUIElement, _ format: String, _ words: String) {
        let matches = XCTNSPredicateExpectation(predicate: NSPredicate(format: format, words), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 10), .completed, element.label)
    }

    func testABoardIsBuiltFromItsOutline() {
        tap("emptyNewBoard")
        tap("toolbarOutline")
        keep("outline-empty")
        add("outlineAddFrame", named: "Plans")
        add("outlineAddNote", named: "Budget")
        add("outlineAddNote", named: "Approval")
        expectCanvas("3 items: Plans, Budget, Approval")

        row("Budget").tap()
        tap("outlineConnect")
        keep("outline-connect")
        let target = first("pickerRow", saying: "Approval")
        XCTAssertTrue(target.waitForExistence(timeout: 10))
        target.tap()
        expect(row("Budget"), "label CONTAINS %@", "leads to Approval")
        expectCanvas("4 items: Plans, Budget, Approval")

        // Read first, it is higher up.
        XCTAssertLessThan(row("Budget").frame.minY, row("Approval").frame.minY)
        tap("outlineLater")
        expect(row("Approval"), "label CONTAINS %@", "comes from Budget")
        XCTAssertGreaterThan(row("Budget").frame.minY, row("Approval").frame.minY)
        keep("outline-reordered")

        tap("outlineMove")
        let outside = first("pickerRow", saying: "Outside All Frames")
        XCTAssertTrue(outside.waitForExistence(timeout: 10))
        outside.tap()
        expect(row("Plans"), "label CONTAINS %@", "1 item")
        keep("outline-moved")
        tap("closeOutline")
        XCTAssertFalse(element("outlineSearch").waitForExistence(timeout: 2))
    }

    func testSearchingTheOutlineGoesToWhatIsFound() {
        tap("emptyNewBoard")
        tap("toolbarOutline")
        for name in ["Milk", "Eggs", "Bread"] { add("outlineAddNote", named: name) }
        tap("outlineSearch")
        app.typeText("mil")
        XCTAssertTrue(row("Milk").waitForExistence(timeout: 10))
        XCTAssertFalse(row("Eggs").exists)
        row("Milk").tap()
        tap("quickDelete")
        expectCanvas("2 items: Eggs, Bread")
    }
}
