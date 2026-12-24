import Foundation
import Testing

@testable import AnyColourCore

@Suite struct MyShapeSyncTests {
    private let files = FileManager.default

    @Test func shapesAddedApartAreAllKept() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        try await ipad.library.shapes.add(valve().contents, named: "Valve")
        try await mac.library.keep("Pump", "Valve")
        try await fixture.settle(ipad, mac)
        #expect(await ipad.library.shapeNames() == ["Pump", "Valve", "Valve"])
        let shapes = await ipad.library.shapes.shapes
        #expect(await mac.library.shapes.shapes == shapes)
        for shape in shapes {
            #expect(try await mac.library.shapes.contents(of: shape) == ipad.library.shapes.contents(of: shape))
        }
        let before = try fixture.contents()
        try await fixture.settle(ipad, mac)
        #expect(try fixture.contents() == before, "nothing is written when nothing has changed")
    }

    @Test func aDeletionWinsOverOldCopiesAndNewNames() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let shapes = try await ipad.library.keep("Pump", "Valve")
        try await fixture.settle(ipad, mac)
        try await ipad.library.shapes.delete(shapes[0].id)
        try await mac.library.shapes.rename(shapes[0].id, to: "Big Pump")
        try await mac.library.shapes.rename(shapes[1].id, to: "Gate Valve")
        // The Mac's old copy is what the iPad sees first.
        try await mac.sync()
        try await ipad.sync()
        #expect(await ipad.library.shapeNames() == ["Gate Valve"])
        try await fixture.settle(mac, ipad)
        #expect(await mac.library.shapeNames() == ["Gate Valve"])
        #expect(try fixture.files(ending: ".bin").count == 1, "what nobody needs any more is gone")
        // Nor does a device that has been away bring it back.
        let late = try fixture.device("late")
        try await late.sync()
        try await ipad.relaunched().sync()
        #expect(await late.library.shapeNames() == ["Gate Valve"])
        #expect(await ipad.library.shapeNames() == ["Gate Valve"])
    }

    @Test func renamesMadeApartEndTheSameEverywhere() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let shape = try #require(try await ipad.library.keep("Pump").first)
        try await fixture.settle(ipad, mac)
        try await ipad.library.shapes.rename(shape.id, to: "A")
        try await mac.library.shapes.rename(shape.id, to: "B")
        try await mac.library.shapes.rename(shape.id, to: "C")
        try await ipad.library.shapes.rename(shape.id, to: "D")
        try await fixture.settle(ipad, mac)
        #expect(await ipad.library.shapeNames() == mac.library.shapeNames())
        #expect(await ipad.library.shapeNames() == ["D"])
    }

    @Test func aShapeWaitsUntilItsContentsHaveArrivedWhole() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.library.keep("Pump")
        try await ipad.sync()
        let there = try #require(try fixture.files(ending: ".bin").first)
        let good = try Data(contentsOf: there)
        try files.removeItem(at: there)
        #expect(try await mac.sync().waiting == 1)
        try Data("not a shape".utf8).write(to: there)
        let report = try await mac.sync()
        #expect(report.problems.count == 1 && report.waiting == 0)
        #expect(await mac.library.shapeNames().isEmpty)
        try await ipad.edit(id) { $0.reword("a", "edited") }
        try await ipad.sync()
        try await mac.sync()
        #expect(try await mac.names(id) == ["b", "edited"], "boards do not wait for shapes")
        try good.write(to: there)
        try await mac.sync()
        #expect(await mac.library.shapeNames() == ["Pump"])
    }

    @Test func nonsenseAboutShapesDoesNotStopBoards() throws {
        let index = SyncIndex(
            catalog: SyncCatalog(),
            boards: [
                UUID(): SyncCopy(
                    file: String(repeating: "a", count: 64), assets: [], seen: SyncVector(), overruled: [])
            ])
        let plain = try JSONEncoder().encode(index)
        let text = try #require(String(bytes: plain, encoding: .utf8))
        #expect(!text.contains("shapes"), "an index without any is as it always was")
        for junk in ["7", "[]", #"{"x":1}"#, #"{"\#(UUID().uuidString)":{"name":"a","file":"../../a"}}"#] {
            let edited = Data(#"{"shapes":\#(junk),\#(text.dropFirst())"#.utf8)
            let read = try JSONDecoder().decode(SyncIndex.self, from: edited)
            #expect(read.boards.count == 1 && read.shapes?.shapes.isEmpty == true)
        }
    }
}
