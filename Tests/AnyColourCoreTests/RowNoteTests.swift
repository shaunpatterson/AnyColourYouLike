import Foundation
import Testing

@testable import AnyColourCore

/// The notes that rows become.
@Suite struct RowNoteTests {
    private let editor = Editor(board: Board(title: ""))

    private func frames() -> [Rect] { editor.selectedItems.map(\.frame) }

    @Test func theyStandInAGridInTheOrderOfTheRowsAndGoTogether() throws {
        editor.insert(.sticky(Sticky(frame: Rect(x: 5_000, y: 0, width: 50, height: 50))))
        let before = editor.board
        let words = (1...12).map { "Row \($0)" }
        let centre = Point(x: 300, y: -200)
        let area = try #require(editor.insertNotes(words, InsertStyles(), around: centre, besideOthers: true))
        #expect(area.center == centre && editor.selectedItems.map(\.text) == words)
        let places = frames()
        #expect(Set(places.map(\.minX)).count == 4 && Set(places.map(\.minY)).count == 3)
        #expect(places[1].minX - places[0].maxX == TidyLayout.gap && places[4].minY - places[0].maxY == TidyLayout.gap)
        #expect(TidyLayout.readingRows(places).joined().elementsEqual(places.indices))

        let settled = editor.board
        editor.tidyUp()
        #expect(editor.board == settled, "they are tidy already")
        editor.undo()
        #expect(editor.board == before, "one step takes all of them away")
    }

    @Test func theyLookLikeTheNotesOneMakesAndGoOnTheLayerInUse() throws {
        var styles = InsertStyles()
        styles.remember(.sticky(Sticky(frame: .init(.zero, .zero), text: "old", color: .blue)))
        editor.insertNotes(["new"], styles, around: .zero, besideOthers: true)
        guard case .sticky(let note) = try #require(editor.selectedItems.first).content else { return }
        #expect(note.color == .blue && note.text == "new")
        #expect(editor.selectedItems.first?.meta.layer == editor.activeLayer)
    }

    @Test func longRowsGetLargerNotesThatTouchNothing() {
        let long = String(repeating: "many words ", count: 200)
        editor.insertNotes([long, "a", "b", long, "c"], InsertStyles(), around: .zero, besideOthers: true)
        let places = frames()
        #expect(places[0].width > places[1].width && places[0].height <= 1.5 * places[0].width)
        for (i, place) in places.enumerated() {
            #expect(places[(i + 1)...].allSatisfy { !$0.insetBy(-9).intersects(place) })
        }
    }

    @Test func theyCoverNothingUnlessTheyWereDroppedThere() {
        let there = Rect(x: -100, y: -100, width: 200, height: 200)
        editor.insert(.sticky(Sticky(frame: there)))
        editor.insertNotes(["a", "b"], InsertStyles(), around: .zero, besideOthers: true)
        #expect(frames().allSatisfy { !$0.intersects(there) })
        editor.insertNotes(["a"], InsertStyles(), around: .zero, besideOthers: false)
        #expect(frames() == [there])
    }

    @Test func aBoardThatOnlyShowsGetsNone() {
        editor.isReadOnly = true
        #expect(editor.insertNotes(["a"], InsertStyles(), around: .zero, besideOthers: true) == nil)
        #expect(editor.board.items.isEmpty && editor.selection.isEmpty)
    }
}
