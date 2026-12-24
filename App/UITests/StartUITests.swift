import XCTest

/// The first minutes of somebody new.
@MainActor
final class StartUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch(allTools: false) }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testTheListTicksItselfAsThingsAreTried() {
        tap("emptyStartHere")
        XCTAssertTrue(element("tool-Draw").waitForExistence(timeout: 10))
        XCTAssertFalse(element("tool-Lasso").exists, "somebody new sees few tools")
        keep("start-new")
        tap("tool-Draw")
        drag(from: (0.8, 0.2), to: (0.9, 0.5))
        let line = NSPredicate(format: "label CONTAINS 'Draw something, checked'")
        XCTAssertTrue(app.descendants(matching: .any).matching(line).firstMatch.waitForExistence(timeout: 10))
        tap("undo")
        let undone = NSPredicate(format: "label CONTAINS 'Undo that, and redo it, checked'")
        XCTAssertTrue(app.descendants(matching: .any).matching(undone).firstMatch.waitForExistence(timeout: 10))
        tap("redo")
        keep("start-ticked")
        tap("tool-more")
        // The setting itself is held in place by how the test launched the app.
        XCTAssertTrue(element("showAllTools").waitForExistence(timeout: 10))
    }
}
