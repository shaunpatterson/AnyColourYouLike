import XCTest

/// Several fingers at once. A simulator has no Pencil and no hands: those are replayed in `PalmTests`.
@MainActor
final class TouchUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    /// The canvas has the keys for the sake of a hardware keyboard, and must not call for the one on screen.
    func testMenusDoNotBringUpAKeyboard() {
        tap("emptyNewBoard")
        for tool in ["tool-Select", "tool-Draw"] {
            tap(tool)
            point(0.5, 0.5).tap()
            for menu in ["insert", "more"] {
                tap(menu)
                XCTAssertFalse(app.keyboards.firstMatch.waitForExistence(timeout: 2), "\(menu) with \(tool)")
                // Outside the menu, which closes it.
                point(0.1, 0.9).tap()
            }
        }
    }

    func testTwoFingersUndoAndThreeRedo() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        drag(from: (0.3, 0.3), to: (0.6, 0.4))
        expectCanvas("1 item")
        canvas.twoFingerTap()
        XCTAssertTrue(app.staticTexts["Undo Drawing"].waitForExistence(timeout: 5))
        expectCanvas("0 items")
        canvas.tap(withNumberOfTaps: 1, numberOfTouches: 3)
        expectCanvas("1 item")
    }

    func testPinchingZoomsAndDrawsNothing() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        XCTAssertEqual(element("zoom").value as? String, "100%")
        // The simulated fingers start closer together than real ones can, so they have a long way to go.
        canvas.pinch(withScale: 16, velocity: 16)
        XCTAssertNotEqual(element("zoom").value as? String, "100%")
        expectCanvas("0 items")
    }
}
