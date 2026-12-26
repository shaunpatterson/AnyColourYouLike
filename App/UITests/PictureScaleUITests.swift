import UIKit
import XCTest

/// Setting the scale of a picture by touch. Nothing here needs a network.
@MainActor
final class PictureScaleUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    /// A plan with a wall round it, pasted from another app.
    private func pastePlan() {
        let size = CGSize(width: 400, height: 300)
        UIPasteboard.general.image = UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemMint.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.darkGray.setStroke()
            context.stroke(CGRect(origin: .zero, size: size).insetBy(dx: 40, dy: 40))
        }
        tap("emptyNewBoard")
        command("paste", "Paste,")
        // The system asks before an app may read what another one has copied, unless scripts/allow-paste.sh has run.
        let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow Paste"]
        if ask.waitForExistence(timeout: 3) { ask.tap() }
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item'"))
    }

    func testTwoPointsAndADistanceMakeAMapToMeasureBy() {
        pastePlan()
        expectScale(false)
        command("calibrate", "Set Scale of Picture…")
        XCTAssertTrue(element("scaleStatus").waitForExistence(timeout: 10))
        keep("scale-points")
        XCTAssertFalse(element("scaleDone").isEnabled)
        tap("scaleDistance")
        element("scaleDistance").typeText("2 km")
        // The keyboard is up, and both ways out are in sight.
        XCTAssertTrue(element("scaleCancel").isHittable)
        XCTAssertTrue(element("scaleDone").isHittable)
        keep("scale-typing")
        tap("scaleDone")
        XCTAssertFalse(element("scaleStatus").waitForExistence(timeout: 2))
        expectScale(true)
        command("legend", "Scale Bar: Bottom Left")
        keep("scale-bar")
        // Taking away the scale can be undone like anything else.
        command("remove scale", "Remove Scale")
        expectScale(false)
        tap("undo")
        expectScale(true)
        keep("scale-back")
    }

    /// Whether the picture has a scale, by whether there is one to take away.
    private func expectScale(_ isThere: Bool) {
        point(0.5, 0.5).tap()
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText("remove scale")
        let found = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Remove Scale'")).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10))
        XCTAssertEqual(found.label.contains("Not available now"), !isThere, found.label)
        app.buttons["Close"].firstMatch.tap()
    }

    func testCancelLeavesThePictureAsItWas() {
        pastePlan()
        command("calibrate", "Set Scale of Picture…")
        XCTAssertTrue(element("scaleStatus").waitForExistence(timeout: 10))
        drag(from: (0.5, 0.8), to: (0.55, 0.7))
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item'"))
        tap("scaleCancel")
        XCTAssertFalse(element("scaleStatus").waitForExistence(timeout: 2))
        tap("undo")
        expectCanvas(NSPredicate(format: "NOT value BEGINSWITH '1 item'"))
    }
}
