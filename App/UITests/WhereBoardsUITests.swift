import XCTest

/// Where the boards are, and the suggestion to keep a copy.
@MainActor
final class WhereBoardsUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testACopyIsSuggestedTwiceAndNeverAgain() throws {
        for button in ["emptyNewBoard", "gridNewBoard", "gridNewBoard"] {
            XCTAssertTrue(element(button).waitForExistence(timeout: 10))
            XCTAssertFalse(element("copySuggestion").exists, "too early to ask")
            tap(button)
            XCTAssertTrue(canvas.waitForExistence(timeout: 10))
            relaunch()
        }
        XCTAssertTrue(element("copySuggestion").waitForExistence(timeout: 10))
        keep("copy-suggestion")
        refuse()
        relaunch()
        expectNoSuggestion()

        try passMonth()
        relaunch()
        refuse()
        try passMonth()
        relaunch()
        expectNoSuggestion()
    }

    func testTheLineLeadsToThePage() {
        XCTAssertTrue(element("copyLine").waitForExistence(timeout: 10))
        XCTAssertTrue(element("copyLine").label.hasPrefix("Only on this iPad"))
        tap("copyLine")
        XCTAssertTrue(element("whereChooseFolder").waitForExistence(timeout: 10))
        keep("where-boards")
        reveal("readableFolder")
        keep("readable-copies")
        reveal("lastWords")
        XCTAssertEqual(element("lastWords").label, "Deleting the app deletes the boards on this iPad.")
        tap("whereDone")
        XCTAssertTrue(element("whereDone").waitForNonExistence(timeout: 10))
        tap("copyLine")
        // One sheet makes way for the other.
        reveal("whereSyncSettings")
        tap("whereSyncSettings")
        XCTAssertTrue(element("chooseSyncFolder").waitForExistence(timeout: 10))
    }

    private func refuse() {
        tap("notNow")
        XCTAssertTrue(element("copySuggestion").waitForNonExistence(timeout: 10))
    }

    private func expectNoSuggestion() {
        XCTAssertTrue(element("gridNewBoard").waitForExistence(timeout: 10))
        XCTAssertFalse(element("copySuggestion").exists)
    }

    /// Puts the last answer a month back, as nobody can wait that long.
    private func passMonth() throws {
        let library = try XCTUnwrap(app.launchEnvironment["ANYCOLOUR_LIBRARY"])
        let file = URL(filePath: library).appending(path: "copies.json")
        var saved = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let answered = try XCTUnwrap(saved["lastRefusal"] as? Double)
        saved["lastRefusal"] = answered - 31 * 24 * 60 * 60
        try JSONSerialization.data(withJSONObject: saved).write(to: file, options: .atomic)
    }
}
