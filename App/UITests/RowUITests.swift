import UIKit
import XCTest

/// Cells of a spreadsheet that become sticky notes.
@MainActor
final class RowUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testCopiedRowsBecomeNotesAndGoTogether() {
        UIPasteboard.general.string = "Milk\t2\tshop\nEggs\t12\tfarm\nBread\t1\tbaker"
        tap("emptyNewBoard")
        command("spreadsheet rows", "Paste as Sticky Notes,")
        // The system asks before an app may read what another one has copied, unless scripts/allow-paste.sh has run.
        let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow Paste"]
        if ask.waitForExistence(timeout: 3) { ask.tap() }
        expectCanvas(NSPredicate(format: "value BEGINSWITH '3 items'"))
        keep("rows-pasted")
        tap("undo")
        expectCanvas(NSPredicate(format: "NOT value BEGINSWITH '3 items'"))
    }
}
