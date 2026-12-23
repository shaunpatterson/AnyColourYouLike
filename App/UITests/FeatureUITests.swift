import XCTest

/// The newer tools, driven through the iPad's menus and sheets.
@MainActor
final class FeatureUITests: XCTestCase {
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

    private func tap(_ identifier: String) {
        let element = app.descendants(matching: .any)[identifier].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 10), "missing \(identifier)")
        element.tap()
    }

    private func button(_ title: String) {
        let element = app.buttons[title].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 10), "missing \(title)")
        element.tap()
    }

    private func expect(_ format: String) {
        let matches = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: canvas)
        XCTAssertEqual(
            XCTWaiter.wait(for: [matches], timeout: 10), .completed, "canvas shows \(String(describing: canvas.value))")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTemplateAndFind() {
        tap("insert")
        button("Template…")
        keep("templates")
        button("Flowchart")
        expect("value CONTAINS 'items'")
        keep("flowchart")
        tap("find")
        tap("findField")
        app.typeText("work")
        let count = app.staticTexts["findCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertTrue(count.label.hasPrefix("1 of"), count.label)
        keep("find")
    }

    func testShapeLibraryStickerAndInspector() {
        tap("tool-shapes")
        button("Shape Library…")
        keep("shapes")
        button("Frame")
        expect("value == '1 item'")
        tap("stickers")
        button("🎯")
        expect("value BEGINSWITH '2 items'")
        tap("format")
        keep("inspector")
        XCTAssertTrue(app.buttons["Copy Style"].waitForExistence(timeout: 10))
    }

    func testScenesPresentationAndTimer() {
        tap("session")
        button("Scenes…")
        tap("addScene")
        button("Done")
        tap("session")
        button("Present Scenes")
        XCTAssertTrue(app.staticTexts["sceneName"].waitForExistence(timeout: 10))
        keep("presenting")
        tap("endPresentation")
        tap("session")
        button("Timer")
        button("5 min")
        XCTAssertTrue(app.descendants(matching: .any)["timer"].waitForExistence(timeout: 10))
        keep("timer")
    }
}
