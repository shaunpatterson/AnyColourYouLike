import XCTest

/// The set square, protractor and compass by touch.
@MainActor
final class GeometryUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func value(_ identifier: String) -> String { element(identifier).value as? String ?? "" }

    func testAToolIsFoundMovedAndPutAwayWithoutChangingTheBoard() {
        tap("emptyNewBoard")
        let empty = canvas.value as? String ?? ""
        command("protractor", "Geometry Tools: Protractor")
        XCTAssertTrue(element("geometryStatus").waitForExistence(timeout: 10))
        XCTAssertEqual(value("geometryStatus"), "angle 45 degrees, turned 0 degrees")
        keep("protractor")
        // Its body, with a pen that would draw with a finger anywhere else.
        tap("tool-Draw")
        drag(from: (0.45, 0.48), to: (0.4, 0.4))
        expectCanvas(empty)
        keep("protractor-moved")
        tap("geometryDone")
        XCTAssertFalse(element("geometryStatus").waitForExistence(timeout: 2))
        expectCanvas(empty)
    }

    func testTheCompassDrawsACircleThatOneUndoTakesAway() {
        tap("emptyNewBoard")
        let empty = canvas.value as? String ?? ""
        command("compass", "Geometry Tools: Compass")
        tap("size-Radius")
        element("size-Radius").typeText("90\n")
        XCTAssertEqual(value("geometryStatus"), "radius 90 pt")
        tap("geometryCircle")
        expectCanvas(NSPredicate(format: "value != %@", empty))
        keep("compass")
        tap("undo")
        expectCanvas(empty)
        XCTAssertTrue(element("geometryStatus").exists, "undo does not touch the tool")
    }
}
