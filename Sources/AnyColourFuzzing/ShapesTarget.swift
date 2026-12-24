import AnyColourCore
import Foundation

/// A person's own shapes: the shelf they are kept on, and files of them that others send.
@MainActor
enum ShapesTarget {
    static func shapes(_ choices: Choices, _ folder: URL) async throws {
        let library = try Library(root: folder.appending(path: "First"))
        var kept: [UUID: (name: String, contents: ShapeContents)] = [:]
        for _ in 0..<(1 + choices.below(3)) {
            guard let contents = try await contents(choices, library) else { continue }
            let name = choices.words()
            let shape = try await library.shapes.add(contents, named: name)
            kept[shape.id] = (MyShape.tidied(name) ?? "Shape", contents)
        }
        try await choices.several(upTo: 6) {
            guard let id = kept.keys.min(by: { $0.uuidString < $1.uuidString }) else { return }
            if choices.below(2) == 0 {
                let name = choices.words()
                try await library.shapes.rename(id, to: name)
                if let tidied = MyShape.tidied(name) { kept[id]?.name = tidied }
            } else {
                try await library.shapes.delete(id)
                kept[id] = nil
            }
        }
        try await holds(library.shapes, kept, "after work on it")
        try await holds(Library(root: folder.appending(path: "First")).shapes, kept, "after a relaunch")
        if choices.below(3) == 0 {
            try await damagedShelf(choices, folder.appending(path: "First"))
        } else {
            try await sent(from: library.shapes, choices, to: Library(root: folder.appending(path: "Second")))
        }
    }

    private static func contents(_ choices: Choices, _ library: Library) async throws -> ShapeContents? {
        let id = choices.uuid()
        var assets: [String] = []
        if choices.once(in: 4) { assets = [try await library.store(for: id).addAsset(Pictures.png)] }
        // A shape is made of anything but files and pages.
        let items = choices.board(atMost: 6, assets: assets).items.filter { item in
            switch item.content {
            case .file: false
            case .picture(let picture): picture.page == nil
            default: true
            }
        }
        return items.isEmpty ? nil : try await library.contents(of: items, on: id)
    }

    private static func holds(
        _ shelf: ShapeShelf, _ expected: [UUID: (name: String, contents: ShapeContents)], _ moment: String
    ) async throws {
        let shapes = await shelf.shapes
        try require(Set(shapes.map(\.id)) == Set(expected.keys), "the shelf has other shapes \(moment)")
        for shape in shapes {
            try require(shape.name == expected[shape.id]?.name, "a shape has another name \(moment): \(shape.name)")
            let contents = try await shelf.contents(of: shape)
            try require(contents == expected[shape.id]?.contents, "a shape is made of something else \(moment)")
        }
    }

    // MARK: Files

    private static func sent(from shelf: ShapeShelf, _ choices: Choices, to other: Library) async throws {
        let shapes = await shelf.shapes
        guard !shapes.isEmpty else { return }
        let whole = try await shelf.export(shapes)
        let isWhole = choices.once(in: 4)
        let bytes = isWhole ? whole : try choices.damagedFile(whole)
        choices.note(bytes.text)
        let arrivals: ShapeShelf.Arrivals
        do { arrivals = try await other.shapes.add(from: bytes) } catch let error as MyShapeError {
            try require(!isWhole, "a file of shapes was refused: \(error)")
            return
        }
        let here = await other.shapes.shapes
        try require(arrivals.added == here.count, "\(arrivals.added) shapes arrived, and \(here.count) are here")
        if isWhole {
            try require(arrivals.unreadable == 0, "a shape could not be read")
            let names = Set(shapes.map(\.name))
            try require(Set(here.map(\.name)) == names, "a shape got another name on the way")
        }
        try await canBeUsed(here, on: other.shapes, choices)
        guard arrivals.unreadable == 0 else { return }
        let again = try await other.shapes.add(from: bytes)
        try require(again.added == 0, "the same file added \(again.added) shapes twice")
    }

    /// Whatever is on the shelf can go on a board, and out again to somebody else.
    private static func canBeUsed(_ shapes: [MyShape], on shelf: ShapeShelf, _ choices: Choices) async throws {
        let editor = Editor(board: Board(title: ""))
        for shape in shapes {
            let contents = try await shelf.contents(of: shape)
            editor.insert(contents, around: choices.point())
            try Checks.canBeRead(editor.board, "with a shape from elsewhere")
            try Checks.isSettled(editor, "with a shape from elsewhere")
        }
        if choices.once(in: 4) { _ = FileTargets.drawn(editor.board) }
        do { _ = try await shelf.export(shapes) } catch { throw Broken("shapes that arrived cannot be sent: \(error)") }
    }

    // MARK: The shelf

    private static func damagedShelf(_ choices: Choices, _ root: URL) async throws {
        let folder = root.appending(path: "Shapes")
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
        guard !names.isEmpty else { return }
        let file = folder.appending(path: choices.once(in: 2) ? "shapes.json" : choices.pick(names))
        let bytes = try choices.damagedFile(Data(contentsOf: file))
        choices.note("\(file.lastPathComponent): \(bytes.text)")
        try bytes.put(at: file)
        let library = try Library(root: root)
        for shape in await library.shapes.shapes {
            try require(MyShape.tidied(shape.name) == shape.name, "a name that is no name: \(shape.name)")
            do { _ = try await library.shapes.contents(of: shape) } catch is MyShapeError { continue }
        }
        let note = Item(content: .sticky(Sticky(frame: choices.rect(), text: "new")))
        let new = try await library.contents(of: [note], on: choices.uuid())
        let shape = try await library.shapes.add(new, named: "new")
        let found = try await Library(root: root).shapes.contents(of: shape)
        try require(found == new, "a shape added to a damaged shelf is lost")
    }
}
