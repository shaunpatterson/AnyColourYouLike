import XCTest

/// A graph of functions, typed and changed by touch.
@MainActor
final class GraphUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func type(_ words: String, into field: String) {
        tap(field)
        element(field).typeText(words)
    }

    func testAGraphIsTypedAndChangedWithADoubleTap() {
        tap("emptyNewBoard")
        command("plot a function", "Graph…")
        XCTAssertTrue(element("formula1").waitForExistence(timeout: 10))
        // The field has the keyboard already.
        app.typeText("y = x^")
        XCTAssertTrue(element("formulaProblem1").waitForExistence(timeout: 10))
        XCTAssertFalse(element("graphDone").isEnabled)
        app.typeText("2")
        keep("graph-sheet")
        tap("graphDone")
        expectCanvas("1 item: y = x^2")
        keep("graph-board")

        point(0.5, 0.5).doubleTap()
        tap("addFormula")
        type("x^2 + y^2 = 9", into: "formula2")
        tap("graphDone")
        expectCanvas("1 item: y = x^2\nx^2 + y^2 = 9")
        keep("graph-two")
        tap("format")
        reveal("editGraph")
        keep("graph-inspector")
    }
}
