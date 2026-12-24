import XCTest

/// Rubbing out part of a line by touch.
@MainActor
final class EraserUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testTheMiddleOfALineIsRubbedOut() {
        tap("emptyNewBoard")
        tap("tool-Draw")
        drag(from: (0.2, 0.4), to: (0.8, 0.4))
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item'"))
        tap("tool-Erase")
        // Again, for its settings.
        tap("tool-Erase")
        button("Part of a Stroke")
        tap("tool-Erase")
        button("Large")
        drag(from: (0.5, 0.3), to: (0.5, 0.5))
        keep("eraser-part")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item'"))
        // Where nothing is left there is nothing to rub out, and whole strokes go at one touch of what is.
        tap("tool-Erase")
        button("Whole Strokes")
        point(0.5, 0.4).tap()
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item'"))
        point(0.3, 0.4).tap()
        expectCanvas("0 items")
    }
}
