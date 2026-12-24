import XCTest

/// Keeping a shape of one's own and using it again, by touch.
@MainActor
final class MyShapeUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testAShapeIsKeptUsedAndDeleted() {
        tap("emptyNewBoard")
        tap("stickers")
        button("🎯")
        command("save to my shapes", "Save to My Shapes…")
        let question = app.alerts.firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 10))
        question.textFields.firstMatch.typeText(" Goal")
        keep("my-shapes-name")
        question.buttons["Save"].tap()

        tap("tool-shapes")
        button("Shape Library…")
        XCTAssertTrue(element("myShape").waitForExistence(timeout: 10))
        keep("my-shapes")
        tap("myShape")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '2 items'"))
        command("goal", "My Shapes: ")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '3 items'"))

        tap("tool-shapes")
        button("Shape Library…")
        tap("myShapeOptions")
        button("Delete…")
        XCTAssertTrue(question.waitForExistence(timeout: 10))
        keep("my-shapes-delete")
        question.buttons["Delete"].tap()
        XCTAssertTrue(element("myShape").waitForNonExistence(timeout: 10))
        button("Cancel")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '3 items'"))
    }
}
