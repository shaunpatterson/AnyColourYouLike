import XCTest

/// Drives the real app on a simulator by touch. The canvas reports what is on it as its value.
@MainActor
protocol BoardDriver: XCTestCase {}

/// The app under test, with the settings it was launched with, so that a test can start it again.
@MainActor
private enum Session {
    static var app = XCUIApplication()
}

extension BoardDriver {
    var app: XCUIApplication { Session.app }

    /// Starts the app in landscape with an empty library of its own, and every tool on the strip.
    func launch() { launch(allTools: true) }

    /// New Board makes a blank board at once, as for somebody who chose Always Start Blank.
    func launch(allTools: Bool) { launch(allTools: allTools, startsBlank: true) }

    func launch(allTools: Bool, startsBlank: Bool) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        Session.app = XCUIApplication()
        app.launchEnvironment["ANYCOLOUR_LIBRARY"] = "/tmp/anycolour-ui-\(UUID().uuidString)"
        // Otherwise it follows the simulator's own Apple Pencil settings.
        app.launchArguments = [
            "-fingerDraws", "<true/>", "-showsAllTools", allTools ? "<true/>" : "<false/>",
            "-alwaysStartsBlank", startsBlank ? "<true/>" : "<false/>",
        ]
        app.launch()
    }

    /// Starts the app again with the library it had.
    func relaunch() {
        app.terminate()
        app.launch()
    }

    var canvas: XCUIElement { element("canvas") }

    func element(_ identifier: String) -> XCUIElement { app.descendants(matching: .any)[identifier].firstMatch }

    func tap(_ identifier: String) {
        XCTAssertTrue(
            element(identifier).waitForExistence(timeout: 10), "missing \(identifier)")
        element(identifier).tap()
    }

    func button(_ title: String) {
        let button = app.buttons[title].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "missing \(title)")
        button.tap()
    }

    /// Runs a command by looking for it with Find a Tool.
    func command(_ words: String, _ title: String) {
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText(words)
        let found = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "missing \(title)")
        found.tap()
    }

    /// A place on the canvas, as fractions of its width and height.
    func point(_ x: Double, _ y: Double) -> XCUICoordinate {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    func drag(from: (Double, Double), to: (Double, Double)) {
        point(from.0, from.1).press(forDuration: 0.05, thenDragTo: point(to.0, to.1))
    }

    func expectCanvas(_ value: String) {
        expectCanvas(NSPredicate(format: "value == %@", value))
    }

    func expectCanvas(_ predicate: NSPredicate) {
        let matches = XCTNSPredicateExpectation(predicate: predicate, object: canvas)
        XCTAssertEqual(
            XCTWaiter.wait(for: [matches], timeout: 10), .completed,
            "canvas shows \(String(describing: canvas.value))")
    }

    /// Scrolls the inspector, menu or sheet in front until a control is there to be touched.
    func reveal(_ identifier: String) {
        XCTAssertTrue(app.collectionViews.firstMatch.waitForExistence(timeout: 10))
        for _ in 0..<8 where !element(identifier).isHittable {
            // The one in front comes last, unless that is the library behind a sheet.
            let lists = app.collectionViews.allElementsBoundByIndex
            (lists.last(where: \.isHittable) ?? lists.last)?.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(element(identifier).isHittable, "\(identifier) is out of reach")
    }

    /// Keeps a picture of the screen with the results, for people to look at.
    func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
