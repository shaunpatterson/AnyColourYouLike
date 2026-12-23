import XCTest

/// The iPad app on a simulator, driven by touch. The canvas reports what is on it as its value.
@MainActor
final class AnyColourUITests: XCTestCase {
    private var app = XCUIApplication()
    private let library = "/tmp/anycolour-ui-\(UUID().uuidString)"

    // XCTest declares this throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launchEnvironment["ANYCOLOUR_LIBRARY"] = library
        app.launch()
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

    private func point(_ x: Double, _ y: Double) -> XCUICoordinate {
        canvas.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    private func drag(from: (Double, Double), to: (Double, Double)) {
        point(from.0, from.1).press(forDuration: 0.05, thenDragTo: point(to.0, to.1))
    }

    private func expectCanvas(_ value: String, file: StaticString = #filePath, line: UInt = #line) {
        let matches = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", value), object: canvas)
        XCTAssertEqual(
            XCTWaiter.wait(for: [matches], timeout: 10), .completed,
            "canvas shows \(String(describing: canvas.value))", file: file, line: line)
    }

    func testInkDrawnWithAFingerSurvivesRelaunch() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        drag(from: (0.3, 0.3), to: (0.6, 0.4))
        tap("tool-Select")
        expectCanvas("1 item")
        // Pencil ink is on the board's undo stack, once.
        tap("undo")
        expectCanvas("0 items")
        tap("redo")
        expectCanvas("1 item")

        app.terminate()
        app.launch()
        tap("card-Untitled")
        expectCanvas("1 item")
    }

    func testShapeAndStickyNoteWithUndo() {
        tap("emptyNewBoard")
        tap("tool-Rectangle")
        drag(from: (0.15, 0.2), to: (0.3, 0.35))
        expectCanvas("1 item")

        tap("tool-Sticky Note")
        point(0.6, 0.3).tap()
        tap("textEditor")
        app.typeText("Ship it")
        tap("textDone")
        expectCanvas("2 items: Ship it")

        tap("undo")
        tap("undo")
        expectCanvas("1 item")
    }

    /// Draw-and-hold goes through PencilKit, the same path a Pencil takes.
    func testHoldingAtTheEndOfAStrokeMakesALine() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        point(0.25, 0.5).press(
            forDuration: 0.05, thenDragTo: point(0.65, 0.5), withVelocity: .default, thenHoldForDuration: 1.2)
        tap("tool-Select")
        point(0.45, 0.5).tap()
        tap("format")
        // Only a line, not ink, offers arrow heads.
        XCTAssertTrue(app.buttons["Toggle End Arrow"].waitForExistence(timeout: 10))
    }

    func testPrintOpensTheSystemSheet() {
        tap("emptyNewBoard")
        tap("tool-Rectangle")
        drag(from: (0.3, 0.3), to: (0.5, 0.5))
        tap("export")
        app.buttons["Print"].firstMatch.tap()
        let sheet = app.navigationBars.matching(
            NSPredicate(format: "identifier CONTAINS[c] 'Print' OR identifier CONTAINS[c] 'Options'"))
        XCTAssertTrue(
            sheet.firstMatch.waitForExistence(timeout: 15) || app.buttons["Cancel"].waitForExistence(timeout: 5))
    }
}
