import XCTest

/// What a new board starts with, by touch and by key.
@MainActor
final class NewBoardUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch(allTools: true, startsBlank: false) }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func expectBlankBoard() {
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        expectCanvas("0 items")
        XCTAssertFalse(element("start-blank").exists)
        XCTAssertFalse(element("clearExamples").exists)
    }

    func testCommandNMakesABlankBoardAtOnce() {
        XCTAssertTrue(element("emptyNewBoard").waitForExistence(timeout: 10))
        app.typeKey("n", modifierFlags: .command)
        expectBlankBoard()
    }

    func testReturnMakesABlankBoardInTheSheet() {
        tap("emptyNewBoard")
        XCTAssertTrue(element("start-blank").waitForExistence(timeout: 10))
        app.typeKey(.return, modifierFlags: [])
        expectBlankBoard()
    }

    func testAMeetingStartsWithExamplesThatGoAwayTogether() {
        tap("emptyNewBoard")
        XCTAssertTrue(element("start-game-map").waitForExistence(timeout: 10))
        keep("new-board")
        tap("start-meeting-notes")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '8 items'"))
        keep("new-board-examples")
        tap("clearExamples")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '6 items'"))
        XCTAssertTrue(element("clearExamples").waitForNonExistence(timeout: 10))
        tap("undo")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '8 items'"))
        tap("keepExamples")
        XCTAssertTrue(element("keepExamples").waitForNonExistence(timeout: 10))
    }

    func testTheRestIsBehindAllTemplates() {
        tap("emptyNewBoard")
        XCTAssertTrue(element("start-blank").waitForExistence(timeout: 10))
        for _ in 0..<4 where !element("allTemplates").isHittable { app.scrollViews.firstMatch.swipeUp(velocity: .slow) }
        tap("allTemplates")
        XCTAssertTrue(element("start-kanban").waitForExistence(timeout: 10))
        keep("new-board-all")
        tap("start-kanban")
        XCTAssertTrue(element("clearExamples").waitForExistence(timeout: 10))
    }

    func testVeryLargeTextLeavesAListOfWords() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        relaunch()
        tap("emptyNewBoard")
        XCTAssertTrue(element("start-cornell-notes").waitForExistence(timeout: 10))
        keep("new-board-large-text")
        tap("start-cornell-notes")
        XCTAssertTrue(element("clearExamples").waitForExistence(timeout: 10))
        keep("new-board-large-text-bar")
    }
}
