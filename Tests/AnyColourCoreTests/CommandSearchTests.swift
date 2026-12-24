import Testing

@testable import AnyColourCore

struct CommandSearchTests {
    private let entries = [
        CommandSearch.Entry(title: "Unlock", words: "unfreeze", place: "Arrange menu"),
        CommandSearch.Entry(title: "Lock", words: "freeze", place: "Arrange menu"),
        CommandSearch.Entry(title: "Photo…", words: "picture camera", place: "Insert menu"),
        CommandSearch.Entry(title: "Export PDF…", words: "save", place: "File menu"),
        CommandSearch.Entry(title: "Export Selection as PDF…", words: "save", place: "File menu"),
        CommandSearch.Entry(title: "Résumé", words: "", place: "File menu"),
    ]

    @Test(arguments: [
        ("lock", [1]), ("LOCK ", [1]), ("freeze", [1]), ("pdf", [3, 4]), ("export selection", [4]),
        ("resume", [5]), ("how do I add a picture", [2]), ("insert", [2]), ("ph", [2]),
        // One slip of the finger: missed, added, wrong and swapped letters, also in a word not finished yet.
        ("phto", [2]), ("photoo", [2]), ("phoyo", [2]), ("hpoto", [2]), ("exprot pdf", [3, 4]), ("pictrue", [2]),
        // Every word has to fit, and a slip in a short word is another word.
        ("photo pdf", []), ("pfd", []), ("zebra", []), ("", []), (" … ", []),
        // Nothing but filler is still something typed.
        ("to", []),
    ])
    func whatIsTypedFindsWhatIsMeant(query: String, expected: [Int]) {
        #expect(CommandSearch.matches(query, in: entries) == expected)
    }

    @Test func anEverydayWordComesAfterTheNameItself() {
        let scanAndText = [
            CommandSearch.Entry(title: "Scan", words: "text", place: ""),
            CommandSearch.Entry(title: "Text", words: "", place: ""),
        ]
        #expect(CommandSearch.matches("text", in: scanAndText) == [1, 0])
    }
}
