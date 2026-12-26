import XCTest

/// Sharing and joining by address, as far as one iPad can show it: the sheets, and what they say.
@MainActor
final class JoinAddressUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testTheJoinSheetTakesAnAddressAndSaysWhatIsWrongWithIt() {
        tap("emptyNewBoard")
        openJoinSheet()
        XCTAssertFalse(element("joinConfirm").isEnabled)
        tap("Enter an Address")
        type("192.168.1.20", into: "joinAddressField")
        type("ABC234", into: "joinCodeField")
        tap("joinConfirm")
        XCTAssertTrue(element("joinAddressTrouble").waitForExistence(timeout: 10))
        keep("join-address")

        // Nothing listens at the first port, so the device itself refuses at once.
        element("joinAddressField").tap()
        element("joinAddressField").typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        XCTAssertTrue(element("joinAddressTrouble").waitForNonExistence(timeout: 10))
        element("joinAddressField").typeText("127.0.0.1:1")
        tap("joinConfirm")
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 30))
        XCTAssertTrue(alert.staticTexts.element(matching: startsWith("Could not join.")).exists)
        alert.buttons["OK"].tap()

        openJoinSheet()
        XCTAssertTrue(element("joinAddressField").waitForExistence(timeout: 10))
        XCTAssertEqual(element("joinAddressField").value as? String, "127.0.0.1:1", "the address was forgotten")
    }

    func testTheHostShowsItsAddressOnlyWhenAsked() {
        tap("emptyNewBoard")
        tap("shareLive")
        tap("shareBoard")
        allowLocalNetwork()
        XCTAssertTrue(element("joinCode").waitForExistence(timeout: 15))
        XCTAssertFalse(element("hostAddress").exists)
        tap("Cannot See This Board?")
        // A machine without any network has none to show, and says so.
        let shown = NSPredicate(format: "identifier IN %@", ["hostAddress", "noHostAddress"])
        XCTAssertTrue(app.staticTexts.matching(shown).firstMatch.waitForExistence(timeout: 10))
        keep("host-address")
    }

    private func openJoinSheet() {
        tap("shareLive")
        tap("joinBoard")
        allowLocalNetwork()
    }

    /// The system may first ask for local network access.
    private func allowLocalNetwork() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
    }

    private func type(_ text: String, into field: String) {
        tap(field)
        element(field).typeText(text)
    }

    private func startsWith(_ words: String) -> NSPredicate { NSPredicate(format: "label BEGINSWITH %@", words) }
}
