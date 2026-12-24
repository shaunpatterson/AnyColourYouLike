import XCTest

/// The library around the boards, and how the system shows the app.
@MainActor
final class LibraryUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testTheAppGoesByItsFullName() {
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(springboard.icons["Any Colour You Like"].firstMatch.waitForExistence(timeout: 10))
    }

    func testSyncExplainsItselfBeforeAFolderIsChosen() {
        app.buttons["Library Options"].firstMatch.tap()
        tap("sync")
        XCTAssertTrue(element("chooseSyncFolder").waitForExistence(timeout: 10))
        keep("sync")
        tap("syncDone")
        XCTAssertTrue(element("emptyNewBoard").waitForExistence(timeout: 10))
    }
}
