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
        element("canvas").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(
            CGVector(dx: -40, dy: 210)
        )
        .press(forDuration: 0.05, thenDragTo: point(0.4, 0.5))
        keep("protractor-moved")
        expectCanvas(empty)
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

    func testInkAlongAnEdgeIsPutOnIt() {
        tap("emptyNewBoard")
        command("protractor", "Geometry Tools: Protractor")
        XCTAssertTrue(element("geometryStatus").waitForExistence(timeout: 10))
        tap("tool-Draw")
        func below(_ x: Double, _ y: Double) -> XCUICoordinate {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: x, dy: y))
        }
        // Just under the base, and not quite level.
        below(-60, 256).press(forDuration: 0.05, thenDragTo: below(100, 263))
        expectCanvas("1 item")
        keep("protractor-ink")
        tap("geometryDone")
        keep("protractor-ink-alone")
        tap("undo")
        expectCanvas("0 items")
    }
}
