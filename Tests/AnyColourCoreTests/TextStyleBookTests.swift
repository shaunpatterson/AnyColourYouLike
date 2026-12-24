import Foundation
import Testing

@testable import AnyColourCore

@Suite struct TextStyleBookTests {
    @Test func savingAgainUnderTheSameNameReplaces() throws {
        var book = TextStyleBook()
        let results = [
            book.save(TextStyle(size: 40), as: " Big "), book.save(TextStyle(size: 50), as: "BIG"),
            book.save(TextStyle(), as: "  \n"),
        ]
        #expect(results == [true, true, false])
        #expect(book.saved.map(\.name) == ["BIG"] && book.saved[0].style.size == 50)
        #expect(book.name(of: TextStyle(size: 50)) == "BIG" && book.name(of: TextStyle(size: 51)) == nil)
        #expect(book.name(of: TextStyle()) == "Body")
        book.save(TextStyle(), as: "Mine")
        #expect(book.name(of: TextStyle()) == "Mine")
        let copy = try JSONDecoder().decode(TextStyleBook.self, from: JSONEncoder().encode(book))
        #expect(copy == book)
        book.remove(book.saved[0].id)
        #expect(book.saved.map(\.name) == ["Mine"])
    }
}
