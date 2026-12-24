import Foundation
import Testing

@testable import AnyColourCore

private final class Desk {
    let root = FileManager.default.temporaryDirectory.appending(path: "shapes-\(UUID().uuidString)")
    var folder: URL { root.appending(path: "Shapes") }

    deinit { try? FileManager.default.removeItem(at: root) }

    func library() throws -> Library { try Library(root: root) }

    func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
}

@Suite struct MyShapeTests {
    @Test func aGroupComesBackWholeOnAnotherBoardAsOneStep() async throws {
        let desk = Desk()
        let source = valve()
        try await desk.library().shapes.add(source.contents, named: "  Gate\n valve ")
        // Read again after a relaunch.
        let shelf = try desk.library().shapes
        let shape = try #require(await shelf.shapes.first)
        #expect(shape.name == "Gate valve")

        let target = Editor(board: Board(title: "Other"))
        target.addLayer(named: "Pipes")
        target.insert(sharedBox(0, "old"))
        let before = target.board
        target.insert(try await shelf.contents(of: shape), around: Point(x: -300, y: 50))
        let made = target.selectedItems
        #expect(made.count == 6 && target.selection.isDisjoint(with: source.selection))
        #expect(target.selectionFrame.map { $0.center.distance(to: Point(x: -300, y: 50)) < 1e-6 } == true)
        #expect(Set(made.map(\.group)).count == 1 && made[0].group != nil)
        #expect(made[0].group != source.board.items[0].group)
        #expect(made.allSatisfy { $0.meta.layer == target.activeLayer })
        guard case .connector(let line) = made[2].content else {
            Issue.record("expected the arrow")
            return
        }
        #expect(line.start.item == made[0].id && line.end.item == made[1].id && line.label == "flow")
        #expect(made[3].content.richText?.spans == source.board.items[3].content.richText?.spans)
        guard case .shape(let page) = made[5].content else { return }
        #expect(page.ruling == .grid && made[5].isCover)

        // Still attached: the arrow follows its box.
        target.selection = [made[1].id]
        target.move(by: Point(x: 0, y: 300))
        guard case .connector(let moved) = target.item(made[2].id)?.content else { return }
        #expect(moved.end.point.y > line.end.point.y + 200)
        target.undo()
        target.undo()
        #expect(target.board == before, "one step")
    }

    @Test func whatTiesAnItemToItsBoardStaysThere() throws {
        let f = FrameFixture()
        let inside = f.note(10, 10)
        let outside = f.note(900, 0)
        let end = Connector.End(item: outside, point: .zero)
        let arrow = f.editor.insert(.connector(Connector(start: Connector.End(item: inside, point: .zero), end: end)))
        f.editor.setLocked(true)
        f.editor.selection = [inside, arrow]
        let kept = try f.editor.contents.items
        #expect(kept.allSatisfy { !$0.locked && $0.meta.container == nil })
        guard case .connector(let line) = kept[1].content, case .connector(let old) = f.editor.item(arrow)?.content
        else { return }
        #expect(line.start.item == inside && line.end.item == nil && line.end.point == old.end.point)

        f.editor.selection = [f.frame]
        #expect(try f.editor.contents.items.count == 2, "a frame brings what is in it")
    }

    @Test func whatCannotBeKeptIsExplained() async throws {
        let desk = Desk()
        let library = try desk.library()
        let id = try await library.create(title: "Plant").id
        let store = await library.store(for: id)
        let logo = try await store.addAsset(Data("logo".utf8))
        let photo = try await store.addAsset(Data(count: ShapeContents.pictureLimit + 1))
        let box = Rect(x: 0, y: 0, width: 9, height: 9)
        func why(_ content: Item.Content) async -> MyShapeError? {
            do { _ = try await library.contents(of: [Item(content: content)], on: id) } catch {
                return error as? MyShapeError
            }
            return nil
        }
        #expect(await why(.picture(Picture(frame: box, asset: logo))) == nil)
        #expect(await why(.picture(Picture(frame: box, asset: logo, page: 1))) == .page)
        #expect(await why(.picture(Picture(frame: box, asset: photo))) == .picturesTooLarge)
        #expect(await why(.picture(Picture(frame: box, asset: String(repeating: "0", count: 64)))) == .missingPicture)
        #expect(await why(.file(FileCard(frame: box, asset: logo, name: "a.mov"))) == .file)
        await #expect(throws: MyShapeError.nothingSelected) { try await library.contents(of: [], on: id) }
        #expect(MyShapeError.picturesTooLarge.errorDescription?.contains("2 MB") == true)
        try await library.setLocked(id, true)
        #expect(await why(sharedBox(0, "secret")) == .locked)
    }

    @Test func aPictureGoesAlong() async throws {
        let desk = Desk()
        let library = try desk.library()
        let id = try await library.create(title: "Plant").id
        let logo = try await library.store(for: id).addAsset(Data("logo".utf8))
        let picture = Item(content: .picture(Picture(frame: Rect(x: 0, y: 0, width: 9, height: 9), asset: logo)))
        let shape = try await library.shapes.add(library.contents(of: [picture], on: id), named: "Logo")
        try await library.deletePermanently(id)
        #expect(try await library.shapes.contents(of: shape).pictures == [logo: Data("logo".utf8)])
    }

    @Test func aNameCutShortAtASpaceIsStillThereAfterARelaunch() async throws {
        let desk = Desk()
        let name = String(repeating: "a", count: 99)
        try await desk.library().keep("\(name) and more")
        #expect(try await desk.library().shapeNames() == [name])
    }

    @Test func namesCanBeChangedAndDeletedShapesLeaveNothing() async throws {
        let desk = Desk()
        let shelf = try desk.library().shapes
        let pump = try await shelf.add(boxShape("a"), named: "Pump")
        let twin = try await shelf.add(boxShape("a"), named: "Twin")
        try await shelf.add(boxShape("b"), named: "valve 10")
        try await shelf.add(boxShape("c"), named: "Valve 9")
        try await shelf.rename(pump.id, to: "Big Pump")
        try await shelf.rename(twin.id, to: "  ")
        let shapes = await shelf.shapes
        #expect(shapes.map(\.name) == ["Big Pump", "Twin", "Valve 9", "valve 10"])
        #expect(MyShape.search("PUMP big", in: shapes).map(\.id) == [pump.id])

        try await shelf.delete(pump.id)
        #expect(try desk.files().count == 4, "the two pumps share a file, which is still there")
        let remaining = try #require(await shelf.shapes.first { $0.id == twin.id })
        _ = try await shelf.contents(of: remaining)
        for shape in await shelf.shapes { try await shelf.delete(shape.id) }
        #expect(try desk.files() == ["shapes.json"])
        #expect(try await desk.library().shapes.shapes.isEmpty)
    }

    // MARK: Hostile files

    @Test func aListWithNonsenseInItKeepsWhatMakesSense() async throws {
        let desk = Desk()
        try await desk.library().keep("Pump")
        let list = desk.folder.appending(path: "shapes.json")
        let text = try #require(String(bytes: try Data(contentsOf: list), encoding: .utf8))
        let good = String(repeating: "a", count: 64)
        let junk = [
            #""../../library":{"name":"a","file":"\#(good)"}"#,
            #""\#(UUID().uuidString)":{"name":"Escape","file":"../../library"}"#,
            #""\#(UUID().uuidString)":{"name":" untidy\n","file":"\#(good)"}"#,
            #""\#(UUID().uuidString)":{"name":"Again","renames":-1,"file":"\#(good)"}"#,
            #""\#(UUID().uuidString)":{"name":"Huge","renames":99999999999999999999,"file":"\#(good)"}"#,
            #""\#(UUID().uuidString)":7"#,
        ]
        let edited = text.replacingOccurrences(
            of: #"{"shapes":{"#, with: #"{"shapes":{\#(junk.joined(separator: ",")),"#)
        try Data(edited.utf8).write(to: list)
        #expect(try await desk.library().shapeNames() == ["Pump"])
    }

    @Test func aListThatCannotBeReadIsPutAsideAndNotOverwritten() async throws {
        let desk = Desk()
        try await desk.library().keep("Pump")
        let ruined = Data("nonsense".utf8)
        try ruined.write(to: desk.folder.appending(path: "shapes.json"))
        let library = try desk.library()
        #expect(await library.shapeNames().isEmpty)
        try await library.keep("Valve")
        #expect(try await desk.library().shapeNames() == ["Valve"])
        #expect(try Data(contentsOf: desk.folder.appending(path: "shapes.damaged.json")) == ruined)
    }

    /// What a stranger could change in a shape, and that would crash, wedge or reach outside if it were believed.
    private static let tampering = [
        (#""version":1"#, #""version":2"#), (#""x":0"#, #""x":1e300"#), (#""x":0"#, #""x":99999999"#),
        (#""width":50"#, #""width":-5"#), (#""version":1"#, #""version":1,"pictures":7"#),
        ("CONTENT", #"{"ink":{"_0":[]}}"#), ("CONTENT", #"{"nonsense":{"_0":{}}}"#),
        ("CONTENT", #"{"picture":{"_0":{"frame":FRAME,"crop":FRAME,"asset":"../../library"}}}"#),
        ("CONTENT", #"{"picture":{"_0":{"frame":FRAME,"crop":FRAME,"asset":"HASH"}}}"#),
        ("CONTENT", #"{"file":{"_0":{"frame":FRAME,"asset":"HASH","name":"a"}}}"#),
    ]

    @Test func hostileContentsAreRefused() throws {
        let good = try #require(String(bytes: try boxShape("a").encoded(), encoding: .utf8))
        let entry = try #require(good.firstMatch(of: /"items":\[(.*)\]/)).1
        let content = try #require(good.firstMatch(of: /"content":(.*),"id"/)).1
        var bad = [
            "", "[]", #"{"version":1,"items":[]}"#, good.replacingOccurrences(of: entry, with: "\(entry),\(entry)"),
        ]
        for (old, new) in Self.tampering {
            let text = good.replacingOccurrences(of: old == "CONTENT" ? String(content) : old, with: new)
                .replacingOccurrences(of: "FRAME", with: #"{"x":0,"y":0,"width":9,"height":9}"#)
                .replacingOccurrences(of: "HASH", with: String(repeating: "a", count: 64))
            #expect(text != good, "\(old) is not there")
            bad.append(text)
        }
        for text in bad {
            #expect(throws: (any Error).self, "\(text)") { try ShapeContents(Data(text.utf8)) }
        }
        _ = try ShapeContents(Data(good.utf8))
        var table = Table(frame: Rect(x: 0, y: 0, width: 9, height: 9), rows: 2, columns: 2)
        table.rows = 1_000
        #expect(throws: MyShapeError.tooLarge) { try ShapeContents([Item(content: .table(table))], pictures: [:]) }
    }

    @Test func contentsThatWereTamperedWithAreNotUsed() async throws {
        let desk = Desk()
        let library = try desk.library()
        let shape = try #require(try await library.keep("Pump").first)
        try boxShape("evil").encoded().write(to: desk.folder.appending(path: "\(shape.file).json"))
        await #expect(throws: MyShapeError.unreadable("Pump")) { try await library.shapes.contents(of: shape) }
        try await library.shapes.delete(shape.id)
        #expect(await library.shapeNames().isEmpty, "it can still be deleted")
    }
}

@Suite struct ShapeSetTests {
    @Test func aLibraryOfShapesCanBeGivenAway() async throws {
        let (mine, theirs) = (Desk(), Desk())
        let (giver, taker) = (try mine.library(), try theirs.library())
        try await giver.shapes.add(valve().contents, named: "Gate valve")
        let shapes = try await giver.keep("Pump", "Tank")
        let file = try await giver.shapes.export(shapes)
        #expect(try await taker.shapes.add(from: file) == ShapeShelf.Arrivals(added: 3))
        #expect(try await taker.shapes.add(from: file) == ShapeShelf.Arrivals(known: 3))
        for (a, b) in zip(shapes, await taker.shapes.shapes) {
            #expect(try await taker.shapes.contents(of: b) == giver.shapes.contents(of: a))
        }
        // What was deleted here comes back when it is asked for, once.
        try await taker.shapes.delete(shapes[1].id)
        #expect(try await taker.shapes.add(from: file) == ShapeShelf.Arrivals(added: 1, known: 2))
        #expect(try await taker.shapes.add(from: file) == ShapeShelf.Arrivals(known: 3))
        #expect(await taker.shapeNames() == ["Gate valve", "Pump", "Tank"])
    }

    @Test func aStrangersFileCostsOnlyWhatIsWrongInIt() async throws {
        let (mine, theirs) = (Desk(), Desk())
        let library = try mine.library()
        let shapes = try await library.keep("Pump", "Tank")
        let file = try #require(String(bytes: try await library.shapes.export(shapes), encoding: .utf8))
        let taker = try theirs.library().shapes
        let spoilt = file.replacingOccurrences(of: #""name":"Tank""#, with: #""name":"\n""#)
        #expect(try await taker.add(from: Data(spoilt.utf8)) == ShapeShelf.Arrivals(added: 1, unreadable: 1))
        #expect(await taker.shapes.map(\.name) == ["Pump"])
        let worthless = [
            "", "{}", "[1]", file.replacingOccurrences(of: #""version":1"#, with: #""version":9"#),
            file.replacingOccurrences(of: "any-colour-you-like-shapes", with: "other"),
            #"{"format":"any-colour-you-like-shapes","version":1,"shapes":[]}"#,
            #"{"format":"any-colour-you-like-shapes","version":1,"shapes":[1,{}]}"#,
            String(repeating: "[", count: 100_000),
        ]
        for text in worthless {
            await #expect(throws: MyShapeError.nothingToRead) { try await taker.add(from: Data(text.utf8)) }
        }
        #expect(await taker.shapes.map(\.name) == ["Pump"])
    }
}
