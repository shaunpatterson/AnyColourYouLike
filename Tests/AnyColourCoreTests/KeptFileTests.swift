import Foundation
import Testing

@testable import AnyColourCore

@Suite struct KeptFileTests {
    /// Whatever was drawn with a pen like that could not be saved.
    @Test func aDamagedFileCountsAsNone() throws {
        var pens = PenSet()
        pens.current.width = 7
        let whole = try JSONEncoder().encode(pens)
        #expect(KeptFile.read(PenSet.self, from: whole) == pens)
        let words = try #require(String(bytes: whole, encoding: .utf8))
        #expect(words.contains(#""width":7"#))
        let huge = Data(words.replacing(#""width":7"#, with: #""width":1e15"#).utf8)
        #expect(KeptFile.read(PenSet.self, from: huge) == nil)
        #expect(KeptFile.read(PenSet.self, from: Data("{".utf8)) == nil)
        #expect(KeptFile.read(PenSet.self, at: URL(filePath: "/nowhere/pens.json")) == nil)
    }
}
