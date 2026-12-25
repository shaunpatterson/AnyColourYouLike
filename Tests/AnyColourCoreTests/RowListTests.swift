import Foundation
import Testing

@testable import AnyColourCore

@Suite struct RowListTests {
    private func pasted(_ text: String) throws -> [[String]] { try RowList(pasted: text).rows }

    private func file(_ text: String, _ kind: String = "csv") throws -> [[String]] {
        try RowList(Data(text.utf8), fileExtension: kind).rows
    }

    // MARK: Pasted

    @Test func cellsOfASpreadsheetBecomeRows() throws {
        let copied = "Milk\t2\tshop\r\nEggs\t12\tfarm\r\n\r\n\t\t\r\nBread\t\tbaker\r\nTea\r\n"
        let list = try RowList(pasted: copied)
        #expect(list.rows == [["Milk", "2", "shop"], ["Eggs", "12", "farm"], ["Bread", "baker"], ["Tea"]])
        #expect(list.notes == ["Milk\n2\nshop", "Eggs\n12\nfarm", "Bread\nbaker", "Tea"])
        #expect(try pasted("a\tb\rc\td") == [["a", "b"], ["c", "d"]], "old Macs and Excel end lines with this")
        #expect(
            try pasted("Sum\t=SUM(A1:A9)\n- 5\t+3") == [["Sum", "=SUM(A1:A9)"], ["- 5", "+3"]], "words stay as is")
    }

    @Test func aCellWithALineBreakStaysOneCell() throws {
        #expect(
            try pasted("One\t\"first\r\nsecond\"\tend\nTwo\t\"say \"\"hi\"\"\nnow\"\n")
                == [["One", "first\nsecond", "end"], ["Two", "say \"hi\"\nnow"]])
        #expect(try pasted("\"a\nb\"\nc") == [["a\nb"], ["c"]], "a single column has no tabs")
    }

    @Test func quotationMarksInOrdinaryWordsStay() throws {
        #expect(
            try pasted("\"Hello,\" she said\n\"Wait\"\n5\" pipe") == [
                ["\"Hello,\" she said"], ["\"Wait\""], ["5\" pipe"],
            ])
        #expect(try pasted("\"never closed\nnext\tcell") == [["\"never closed"], ["next", "cell"]])
    }

    @Test func theMarksOfAListAreRemoved() throws {
        let wanted = [["milk"], ["eggs"], ["bread"]]
        #expect(try pasted("- milk\n- eggs\n\n- bread") == wanted)
        #expect(try pasted("• milk\n  ◦ eggs\n* bread") == wanted)
        #expect(try pasted("1. milk\n2) eggs\n10. bread\n") == wanted)
        #expect(try pasted("- [ ] milk\n- [x] eggs\n☐ bread") == wanted)
        #expect(try pasted("•\tmilk\n\t•\teggs\n3.\tbread") == wanted, "as word processors copy lists")
        #expect(
            try pasted("Shopping\n-5 degrees\n1984. A novel\n3.5 l milk\n#1")
                == [["Shopping"], ["-5 degrees"], ["1984. A novel"], ["3.5 l milk"], ["#1"]])
    }

    @Test func aCSVCopiedAsTextIsATable() throws {
        #expect(
            try pasted("name,age\n\"Smith, Ann\",4\nBob,5") == [["name", "age"], ["Smith, Ann", "4"], ["Bob", "5"]])
        #expect(
            try pasted("name;age\nAnn;4,5\nBob;5,25;x") == [["name", "age"], ["Ann", "4,5"], ["Bob", "5,25", "x"]])
    }

    @Test(arguments: [
        "Milk, eggs\nBread, butter", "Dear Ann,\nthank you,", "one,two", "Milk 1,50\nBread 2,25",
        "1,000,000\n2,500", "a,b\njust words",
    ])
    func sentencesAndNumbersAreNoTable(_ text: String) throws {
        #expect(try pasted(text) == text.split(separator: "\n").map { [String($0)] })
    }

    // MARK: Files

    @Test func filesWithCommasSemicolonsOrTabsAreRead() throws {
        let wanted = [["Name", "Note"], ["Ann", "a, b;\nc"], ["Bob"], ["Eve", "say \"hi\"", "more"]]
        for separator in [",", ";"] {
            let text = ["Name|Note", "Ann|\"a, b;\r\nc\"", "", "Bob|", "Eve|\"say \"\"hi\"\"\"|more"]
                .joined(separator: "\r\n").replacing("|", with: separator)
            #expect(try file(text) == wanted)
            #expect(try file("\u{FEFF}" + text) == wanted, "a byte order mark is no letter")
        }
        #expect(try file("Name\tNote\nAnn\t\"a\tb\"\n", "tsv") == [["Name", "Note"], ["Ann", "a\tb"]])
        #expect(try file("My list\nprice;1,5\nother;2,5\n") == [["My list"], ["price", "1,5"], ["other", "2,5"]])
        #expect(try file("sep=;\r\na,b;c") == [["a,b", "c"]])
        #expect(try file("- one\n\"two\"\nthree") == [["- one"], ["two"], ["three"]], "a file says what it means")
    }

    @Test func filesAreReadInTheirOwnEncoding() throws {
        let text = "Café,naïve\nü,ß"
        for encoding in [String.Encoding.utf8, .utf16, .windowsCP1252] {
            let data = try #require(text.data(using: encoding))
            #expect(try RowList(data, fileExtension: "csv").rows == [["Café", "naïve"], ["ü", "ß"]])
        }
    }

    // MARK: Strangers

    @Test func whatIsTooMuchIsLeftOutAndCounted() throws {
        let many = try RowList(pasted: String(repeating: "row\n\n", count: RowList.rowLimit + 3))
        #expect(many.rows.count == RowList.rowLimit && many.skipped == 3 && many.shortened == 0)

        let wide = try RowList(pasted: "a\n" + String(repeating: "x\t", count: RowList.cellLimit + 1))
        #expect(wide.rows.map(\.count) == [1, RowList.cellLimit] && wide.shortened == 1)

        // One letter with any number of marks on it is still long.
        let marks = "e" + String(repeating: "\u{301}", count: 50_000)
        let long = try RowList(pasted: "\(marks)\tend\n\(String(repeating: "y", count: RowList.textLimit))")
        #expect(long.notes.map(\.unicodeScalars.count) == [RowList.textLimit, RowList.textLimit])
        #expect(long.shortened == 1 && long.skipped == 0)

        let two = try RowList(pasted: "ab\t" + String(repeating: "z", count: RowList.textLimit))
        #expect(two.notes[0].count == RowList.textLimit && two.notes[0].hasPrefix("ab\nzz"))
    }

    @Test func hugeTextsAndOtherFilesAreRefused() {
        let huge = String(repeating: "a", count: ImportLimit.bytes + 1)
        #expect(throws: InterchangeError.tooLarge) { try RowList(Data(huge.utf8), fileExtension: "csv") }
        #expect(throws: InterchangeError.tooLarge) { try RowList(pasted: huge) }
        #expect(throws: InterchangeError.unrecognised) { try RowList(Data([0x50, 0x4B, 0, 1]), fileExtension: "csv") }
    }

    @Test func whatCannotBeSeenIsDropped() throws {
        #expect(try pasted("a\u{0}\u{1}b\u{0B}c\td") == [["ab\nc", "d"]])
        #expect(try pasted(" \n\t\n\r\n").isEmpty && file("").isEmpty)
    }
}
