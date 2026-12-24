import XCTest

/// Pages, and printing as far as the system's own panel, by touch.
@MainActor
final class PrintUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func command(_ words: String, _ title: String) {
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText(words)
        let found = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "missing \(title)")
        found.tap()
    }

    private func expectSummary(_ words: String) {
        let summary = element("printSummary")
        let matches = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label BEGINSWITH %@", words), object: summary)
        XCTAssertEqual(XCTWaiter.wait(for: [matches], timeout: 10), .completed, summary.label)
    }

    func testAPageIsPrintedAtItsOwnSizeAndAsAPoster() {
        tap("emptyNewBoard")
        command("new page a4", "New Page: A4")
        expectCanvas("1 item: Page 1")
        command("cornell", "Paper: Cornell")
        keep("page-cornell")
        tap("format")
        reveal("pageRuling")
        keep("page-inspector")
        tap("format")

        command("print", "Print…")
        tap("printPaper")
        button("A4")
        expectSummary("1 sheet of A4, at 100%")
        keep("print-page")
        tap("printLayout")
        button("Poster")
        expectSummary("2 sheets of A4, 1 across and 2 down")
        keep("print-poster")
        tap("printNow")
        // The panel belongs to the system.
        XCTAssertTrue(app.staticTexts["Paper Size"].waitForExistence(timeout: 20))
        keep("print-panel")
    }
}
