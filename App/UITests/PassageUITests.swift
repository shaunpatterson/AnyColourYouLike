import UIKit
import XCTest

/// Picking words on a PDF page and making a note that leads back to them, by touch.
@MainActor
final class PassageUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    /// A page with one line of large words in its middle.
    private static var page: Data {
        let paper = CGRect(x: 0, y: 0, width: 400, height: 300)
        return UIGraphicsPDFRenderer(bounds: paper).pdfData { context in
            context.beginPage()
            NSAttributedString(string: "Light bends in glass", attributes: [.font: UIFont.systemFont(ofSize: 32)])
                .draw(at: CGPoint(x: 40, y: 130))
        }
    }

    private func pastePage() {
        UIPasteboard.general.setData(Self.page, forPasteboardType: "com.adobe.pdf")
        tap("more")
        tap("findTool")
        XCTAssertTrue(element("toolField").waitForExistence(timeout: 10))
        element("toolField").typeText("paste")
        let paste = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Paste,'")).firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 10))
        paste.tap()
        // The system asks before an app may read what another one has copied, unless scripts/allow-paste.sh has run.
        let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow Paste"]
        if ask.waitForExistence(timeout: 3) { ask.tap() }
        expectCanvas(NSPredicate(format: "value BEGINSWITH '1 item'"))
    }

    func testAPassageBecomesANoteThatLeadsBack() {
        tap("emptyNewBoard")
        pastePage()
        tap("quickSelectText")
        keep("passage-mode")
        drag(from: (0.4, 0.5), to: (0.6, 0.5))
        XCTAssertTrue(element("passageWords").waitForExistence(timeout: 10))
        keep("passage-picked")
        tap("passageHighlight")
        tap("passageNote")
        keep("passage-note")
        expectCanvas(NSPredicate(format: "value BEGINSWITH '3 items'"))
        tap("passageDone")
        // The note is beside the page.
        point(0.8, 0.6).tap()
        tap("quickSource")
        keep("passage-source")
    }
}
