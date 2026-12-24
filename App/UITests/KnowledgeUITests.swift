import XCTest

/// A knowledge map, typed and then drawn on by touch.
@MainActor
final class KnowledgeUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testAMapIsTypedWithTheButtonsForArrows() {
        tap("emptyNewBoard")
        command("knowledge graph", "Knowledge Map…")
        tap("mapText")
        element("mapText").typeText("Ann")
        tap("mapMark-Arrow")
        XCTAssertTrue(element("mapProblem").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["mapDone"].firstMatch.isEnabled)
        element("mapText").typeText("Ben, Cy")
        keep("map-sheet")
        tap("mapTheme-Sketch")
        tap("mapDone")
        keep("map-board")
        tap("quickMap")
        keep("map-menu")
    }
}
