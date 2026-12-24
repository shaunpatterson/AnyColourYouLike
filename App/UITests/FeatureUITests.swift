import XCTest

/// The newer tools, driven through the iPad's menus and sheets.
@MainActor
final class FeatureUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testTemplateAndFind() {
        tap("emptyNewBoard")
        tap("insert")
        button("Template…")
        keep("templates")
        tap("start-flowchart")
        expectCanvas(NSPredicate(format: "value CONTAINS 'items'"))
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
        tap("emptyNewBoard")
        tap("tool-shapes")
        button("Shape Library…")
        keep("shapes")
        button("Frame")
        expectCanvas(NSPredicate(format: "value == '1 item'"))
        tap("stickers")
        button("🎯")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '2 items'"))
        tap("format")
        keep("inspector")
        XCTAssertTrue(app.buttons["Copy Style"].waitForExistence(timeout: 10))
    }

    func testScenesPresentationAndTimer() {
        tap("emptyNewBoard")
        tap("more")
        button("Scenes…")
        tap("addScene")
        button("Done")
        tap("more")
        button("Present Scenes")
        XCTAssertTrue(app.staticTexts["sceneName"].waitForExistence(timeout: 10))
        keep("presenting")
        tap("endPresentation")
        tap("more")
        button("Timer")
        button("5 min")
        XCTAssertTrue(app.descendants(matching: .any)["timer"].waitForExistence(timeout: 10))
        keep("timer")
    }
}
