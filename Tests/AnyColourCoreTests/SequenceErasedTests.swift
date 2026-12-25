import Testing

@testable import AnyColourCore

/// What is written over or deleted on the board, as the builder finds it.
struct SequenceErasedTests {
    private let d: SequenceOnDesk
    private var editor: Editor { d.editor }

    init() throws { d = try SequenceOnDesk() }

    @Test func wordsGoBothWays() throws {
        editor.setText("Three!", of: try d.part("2.note").id)
        editor.setText("Otherwise: maybe", of: try d.part("5.tag").id)
        let kinds = try d.known().diagram.steps.map(\.kind)
        #expect(kinds[2] == .note(.init(.over, of: ["B"], words: "Three!")) && kinds[5] == .branch(words: "maybe"))
        try d.change { $0.steps[2].kind = .note(.init(.over, of: ["B"], words: "3")) }
        #expect(try d.part("2.note").text == "3")
    }

    @Test(arguments: [("maybe", "maybe"), ("", "y")])
    func aTagMayLoseItsFirstWord(typed: String, words: String) throws {
        editor.setText(typed, of: try d.part("5.tag").id)
        #expect(try d.known().diagram.steps[5].kind == .branch(words: words))
    }

    @Test func dashesGoBothWaysUntilTheBuilderSaysOtherwise() throws {
        func dash(_ key: String) throws -> LineDash? {
            guard case .connector(let line) = try d.part(key).content else { return nil }
            return line.dash
        }
        editor.selection = [try d.part("0.line").id]
        editor.setLineStyle { $0.dash = .dotted }
        try d.change { $0.title = "New" }
        #expect(try dash("0.line") == .dotted && dash("4.line") == nil)
        try d.change { diagram in
            for i in [0, 4] {
                guard case .message(var message) = diagram.steps[i].kind else { continue }
                message.isDashed = true
                diagram.steps[i].kind = .message(message)
            }
        }
        #expect(try dash("0.line") == .dashed && dash("4.line") == .dashed)
    }

    @Test func onlyWhatWasDoneIsTold() {
        #expect(SequenceOnBoard.ByHand(restyled: 2).words == "You have restyled 2 parts by hand.")
    }

    @Test func aDeletedBarOrTagLeavesTheStep() throws {
        try d.delete("0.bar", "5.tag", "3.tag")
        let known = try d.known()
        guard case .message(let first) = known.diagram.steps[0].kind else { return }
        #expect(first.bar == .unchanged && known.diagram.steps.count == 8)
        #expect(known.byHand == .init(missing: 2))
        try d.delete("5.rule")
        #expect(try d.known().diagram.steps.count == 7, "now the block has one part")
    }

    @Test func somebodyLeavesWhenNothingOfThemIsLeft() throws {
        try d.delete("@C.box")
        #expect(try d.known().diagram.participants.count == 3 && d.known().byHand.missing == 1)
        try d.delete("@C.life")
        #expect(try d.known().diagram.participants.map(\.id) == ["A", "B"] && d.known().byHand.isEmpty)
        try d.delete("@A.box", "@A.life")
        #expect(try d.known().diagram.participants.count == 2, "there is still what they say")
    }
}
