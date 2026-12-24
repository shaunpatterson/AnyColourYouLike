import XCTest

/// Sharing, the assistant and the floating selection actions, as they appear on an iPad.
@MainActor
final class CollaborationUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testSharingShowsAJoinCode() {
        tap("emptyNewBoard")
        keep("toolbar")
        tap("shareLive")
        keep("sharemenu")
        tap("shareBoard")
        // The system may first ask for local network access.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        XCTAssertTrue(element("joinCode").waitForExistence(timeout: 15))
        XCTAssertEqual(element("joinCode").label.count, 6)
        keep("joincode")
    }

    func testSelectionActionsDuplicateAddAndDelete() {
        tap("emptyNewBoard")
        tap("tool-Sticky Note")
        point(0.3, 0.4).tap()
        tap("textDone")
        expectCanvas("1 item")
        keep("selectionbar")
        tap("quickNote")
        tap("textDone")
        expectCanvas("2 items")
        tap("quickDuplicate")
        expectCanvas("3 items")
        tap("quickDelete")
        expectCanvas("2 items")
        tap("assistant")
        keep("assistant")
    }
}
