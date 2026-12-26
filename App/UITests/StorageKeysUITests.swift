import XCTest

/// The pages of Storage and of Keyboard Shortcuts, as they open on an iPad.
@MainActor
final class StorageKeysUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    func testStorageListsTheBoardAndWhatItTakes() {
        tap("emptyNewBoard")
        tap("tool-Sticky Note")
        point(0.5, 0.4).tap()
        tap("textDone")
        expectCanvas("1 item")
        command("storage", "Storage…")
        let total = element("storageTotal")
        XCTAssertTrue(total.waitForExistence(timeout: 20))
        XCTAssertTrue(element("storage-Untitled").waitForExistence(timeout: 20), "the board is not listed")
        // Zero is how the formatter says that nothing was found, and a board with a note takes some room.
        XCTAssertFalse((total.value as? String ?? "").hasPrefix("Zero"), "total \(String(describing: total.value))")
        XCTAssertFalse(element("storage-Untitled").label.contains("Zero"), element("storage-Untitled").label)
        keep("storage")
    }

    func testTheListFindsACommandAndShowsItsKey() {
        tap("emptyNewBoard")
        command("keyboard shortcuts", "Keyboard Shortcuts…")
        XCTAssertTrue(element("keysSearch").waitForExistence(timeout: 10))
        element("keysSearch").tap()
        element("keysSearch").typeText("undo")
        let undo = element("key-Undo")
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "Undo is not in the list")
        XCTAssertNotEqual(undo.value as? String, "No shortcut")
        keep("keys")
        // Words that no command has leave nothing in the list.
        element("keysSearch").typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "zzqx")
        XCTAssertTrue(undo.waitForNonExistence(timeout: 10), "Undo is listed for zzqx")
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'key-'"))
        XCTAssertEqual(rows.count, 0)
        tap("keysDone")
        XCTAssertTrue(element("keysSearch").waitForNonExistence(timeout: 10))
    }
}
