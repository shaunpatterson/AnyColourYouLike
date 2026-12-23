import XCTest

/// The handwriting gym from start to score, writing with a finger.
final class GymUITests: XCTestCase {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { continueAfterFailure = false }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { await XCUIApplication().terminate() }

    @MainActor
    func testPracticeWriteAndMark() {
        let app = XCUIApplication()
        app.launchEnvironment["ANYCOLOUR_LIBRARY"] = NSTemporaryDirectory() + UUID().uuidString
        app.launch()
        capture(app, "home")
        app.buttons["Library Options"].firstMatch.tap()
        app.buttons["gym"].firstMatch.tap()
        XCTAssertTrue(app.buttons["gymStart"].waitForExistence(timeout: 5))
        capture(app, "gym-start")

        app.buttons["gymStart"].tap()
        let phrase = app.staticTexts["gymPhrase"]
        XCTAssertTrue(phrase.waitForExistence(timeout: 5))
        let first = phrase.label
        XCTAssertFalse(app.buttons["gymNext"].isEnabled)
        // One tall stroke per word is enough to tell the words apart.
        let pad = app.descendants(matching: .any)["writingPad"].firstMatch
        let words = first.split(separator: " ").count
        for index in 0..<words { stroke(pad, x: 0.1 + 0.8 * Double(index) / Double(words)) }
        capture(app, "gym-copy")
        app.buttons["gymNext"].tap()
        let moved = expectation(for: NSPredicate(format: "label != %@", first), evaluatedWith: phrase)
        wait(for: [moved], timeout: 20)

        while app.buttons["gymSkip"].exists { app.buttons["gymSkip"].tap() }
        XCTAssertTrue(app.buttons["gymRead"].waitForExistence(timeout: 5))
        writeWord(pad)
        capture(app, "gym-free")
        app.buttons["gymRead"].tap()
        let word = app.buttons["gymWord"].firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 20), "nothing was read")
        capture(app, "gym-marking")

        word.tap()
        let field = app.textFields["gymCorrection"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        capture(app, "gym-correcting")
        field.tap()
        field.typeText("X")
        app.buttons["gymUse"].tap()
        app.buttons["gymSave"].tap()
        XCTAssertTrue(app.staticTexts["gymScore"].waitForExistence(timeout: 10))
        capture(app, "gym-score")
    }

    @MainActor
    func testAboutNamesTheAuthor() {
        let app = XCUIApplication()
        app.launchEnvironment["ANYCOLOUR_LIBRARY"] = NSTemporaryDirectory() + UUID().uuidString
        app.launch()
        app.buttons["Library Options"].firstMatch.tap()
        app.buttons["about"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Made by Shaun Patterson"].waitForExistence(timeout: 5))
        capture(app, "about")
    }

    @MainActor
    private func stroke(_ pad: XCUIElement, x: Double) {
        drag(pad, from: (x, 0.3), to: (x + 0.03, 0.7))
    }

    /// HELL in straight strokes, one letter to a tuple of lines.
    @MainActor
    private func writeWord(_ pad: XCUIElement) {
        let (top, middle, bottom) = (0.35, 0.5, 0.65)
        func line(_ a: (Double, Double), _ b: (Double, Double)) { drag(pad, from: a, to: b) }
        line((0.20, top), (0.20, bottom))
        line((0.28, top), (0.28, bottom))
        line((0.20, middle), (0.28, middle))
        line((0.33, top), (0.33, bottom))
        line((0.33, top), (0.40, top))
        line((0.33, middle), (0.39, middle))
        line((0.33, bottom), (0.40, bottom))
        for x in [0.45, 0.56] {
            line((x, top), (x, bottom))
            line((x, bottom), (x + 0.07, bottom))
        }
    }

    @MainActor
    private func drag(_ pad: XCUIElement, from: (Double, Double), to: (Double, Double)) {
        pad.coordinate(withNormalizedOffset: CGVector(dx: from.0, dy: from.1))
            .press(forDuration: 0.05, thenDragTo: pad.coordinate(withNormalizedOffset: CGVector(dx: to.0, dy: to.1)))
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
