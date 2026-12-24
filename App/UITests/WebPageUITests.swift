import XCTest

/// A board as a web page, by touch, as far as the system's own panel for saving.
@MainActor
final class WebPageUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func writeNote(_ words: String) {
        tap("emptyNewBoard")
        tap("tool-Sticky Note")
        point(0.5, 0.4).tap()
        tap("textEditor")
        app.typeText(words)
        tap("textDone")
        expectCanvas("1 item: \(words)")
    }

    /// Waits for the page to be written, which is when it can be saved.
    private func savePage() {
        XCTAssertTrue(element("webPageSize").waitForExistence(timeout: 20))
        keep("web-page")
        tap("saveWebPage")
        // The panel belongs to the system.
        let done = app.buttons.matching(NSPredicate(format: "label IN {'Save', 'Move', 'Export'}")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 20))
        keep("web-page-saving")
    }

    func testTheSizeIsSeenBeforeThePageIsSaved() {
        writeNote("Plan")
        command("html", "Export Web Page…")
        savePage()
    }

    func testCoversAreAskedAboutFirst() {
        writeNote("Paris")
        command("hide answer", "Covers: Cover Selection")
        expectCanvas("2 items")
        command("html", "Export Web Page…")
        button("Keep Covered")
        savePage()
    }
}
