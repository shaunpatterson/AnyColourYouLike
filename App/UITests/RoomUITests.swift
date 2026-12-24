import XCTest

/// Making room in the middle of a board by touch.
@MainActor
final class RoomUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    private func note(_ words: String, at y: Double) {
        tap("tool-Sticky Note")
        drag(from: (0.4, y), to: (0.5, y + 0.12))
        app.typeText(words)
        tap("textDone")
    }

    /// Where VoiceOver meets a note.
    private func top(_ words: String) -> Double {
        let note = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Sticky note, \(words)")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 10), "missing \(words)")
        return note.frame.minY
    }

    func testADragMovesWhatIsBelowAndOneUndoBringsItBack() {
        tap("emptyNewBoard")
        note("first", at: 0.15)
        note("second", at: 0.35)
        let (first, second) = (top("first"), top("second"))
        tap("tool-Make Room")
        XCTAssertTrue(element("roomStatus").waitForExistence(timeout: 10))
        drag(from: (0.2, 0.31), to: (0.2, 0.51))
        keep("room-made")
        XCTAssertEqual(top("first"), first, accuracy: 1)
        XCTAssertGreaterThan(top("second"), second + 80)
        tap("undo")
        XCTAssertEqual(top("second"), second, accuracy: 1)
        tap("roomMore")
        tap("roomDone")
        XCTAssertFalse(element("roomStatus").waitForExistence(timeout: 2))
        expectCanvas("2 items: first, second")
    }
}
