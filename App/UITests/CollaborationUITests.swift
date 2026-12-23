import XCTest

/// Sharing, the assistant and the floating selection actions, as they appear on an iPad.
@MainActor
final class CollaborationUITests: XCTestCase {
    private var app = XCUIApplication()
    private let library = "/tmp/anycolour-ui-\(UUID().uuidString)"

    // XCTest declares this throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchEnvironment["ANYCOLOUR_LIBRARY"] = library
        app.launch()
        tap("emptyNewBoard")
    }

    // XCTest declares this throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws {
        app.terminate()
    }

    private var canvas: XCUIElement { app.descendants(matching: .any)["canvas"].firstMatch }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func tap(_ identifier: String) {
        XCTAssertTrue(element(identifier).waitForExistence(timeout: 10), "missing \(identifier)")
        element(identifier).tap()
    }

    private func expect(_ value: String) {
        let matches = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", value), object: canvas)
        XCTAssertEqual(
            XCTWaiter.wait(for: [matches], timeout: 10), .completed, "canvas shows \(String(describing: canvas.value))")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testSharingShowsAJoinCode() {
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
        tap("tool-Sticky Note")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4)).tap()
        tap("textDone")
        expect("1 item")
        keep("selectionbar")
        tap("quickNote")
        tap("textDone")
        expect("2 items")
        tap("quickDuplicate")
        expect("3 items")
        tap("quickDelete")
        expect("2 items")
        tap("assistant")
        keep("assistant")
    }
}
