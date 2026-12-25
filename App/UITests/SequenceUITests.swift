import XCTest

/// A sequence diagram built and changed by touch.
@MainActor
final class SequenceUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testADiagramIsBuiltByNamingPeopleAndSayingWhatHappens() {
        tap("emptyNewBoard")
        command("sequence", "Sequence Diagram…")
        tap("newParticipants")
        app.typeText("Browser, Server\n")
        XCTAssertTrue(element("participant-Server").waitForExistence(timeout: 10))
        tap("nextWords")
        app.typeText("Log in\n")
        XCTAssertTrue(element("stepWords1").waitForExistence(timeout: 10))
        app.typeText("Welcome\n")
        XCTAssertTrue(element("stepWords2").waitForExistence(timeout: 10))
        keep("sequence-builder")
        tap("sequenceDone")
        keep("sequence-board")

        // It is put in the middle of what is in sight, which is higher up while there is a keyboard.
        point(0.5, 0.4).doubleTap()
        XCTAssertTrue(element("stepWords2").waitForExistence(timeout: 10))
        tap("addNote")
        app.typeText("The password is never stored")
        keep("sequence-note")
        tap("sequenceDone")
        XCTAssertFalse(element("stepWords2").waitForExistence(timeout: 2))
    }
}
