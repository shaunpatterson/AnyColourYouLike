#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// Block capitals as pen paths in a box 6 wide and 10 tall.
    private let glyphs: [Character: [[(Double, Double)]]] = [
        "H": [[(0, 0), (0, 10)], [(6, 0), (6, 10)], [(0, 5), (6, 5)]],
        "E": [[(6, 0), (0, 0), (0, 10), (6, 10)], [(0, 5), (5, 5)]],
        "L": [[(0, 0), (0, 10), (6, 10)]],
        "O": [[(2, 0), (4, 0), (6, 2), (6, 8), (4, 10), (2, 10), (0, 8), (0, 2), (2, 0)]],
        "T": [[(0, 0), (6, 0)], [(3, 0), (3, 10)]],
    ]

    private func write(_ text: String) -> [Stroke] {
        var strokes: [Stroke] = []
        for (column, character) in text.enumerated() {
            for path in glyphs[character] ?? [] {
                var points: [StrokePoint] = []
                for (from, to) in zip(path, path.dropFirst()) {
                    for step in 0...12 {
                        let t = Double(step) / 12
                        points.append(
                            StrokePoint(
                                x: (Double(column) * 9 + from.0 + (to.0 - from.0) * t) * 6,
                                y: (from.1 + (to.1 - from.1) * t) * 6, timeOffset: Double(points.count) / 100,
                                width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2,
                                secondaryScale: 1, threshold: 0))
                    }
                }
                strokes.append(
                    Stroke(
                        inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points))
            }
        }
        return strokes
    }

    @MainActor
    private final class Readings {
        var count = 0

        init(_ model: AppModel) {
            model.inkText.recognize = { [weak self] strokes in
                self?.count += 1
                return try await Handwriting.recognize(strokes)
            }
        }
    }

    @MainActor
    struct InkSearchTests {
        @Test func findMatchesHandwritingAlongsideTypedTextAndReadsInkOnlyWhenItChanges() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            let readings = Readings(model)
            await model.newBoard()
            let editor = try #require(model.editor)
            let ink = editor.insert(.ink(write("HELLO")))
            let note = editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 200, width: 99, height: 99), text: "hello")))
            #expect(model.find("hello").map(\.id) == [note], "not read yet")
            await model.readHandwriting()
            #expect(model.find("hello").map(\.id) == [note, ink])
            #expect(model.find("zebra").isEmpty && model.find("").isEmpty)

            editor.selection = [ink]
            editor.move(by: Point(x: 40, y: 12))
            await model.readHandwriting()
            #expect(readings.count == 1 && model.find("hello").count == 2, "moving ink does not change it")

            editor.update(ink) { $0 = .ink(write("HOTEL")) }
            await model.readHandwriting()
            #expect(readings.count == 2)
            #expect(model.find("hotel").map(\.id) == [ink] && model.find("hello").map(\.id) == [note])

            editor.moveSelection(toLayer: editor.addLayer(named: "Hidden"))
            editor.setLayer(try #require(editor.board.layers.first).id, hidden: true)
            #expect(model.find("hotel").isEmpty)
            await model.close()
        }

        @Test func writingOnANoteIsFoundWithTheNoteAndReadInOnePiece() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            let readings = Readings(model)
            await model.newBoard()
            let editor = try #require(model.editor)
            let note = editor.insert(.sticky(Sticky(frame: Rect(x: -20, y: -20, width: 400, height: 200))))
            for stroke in write("HELLO") { editor.addStroke(stroke, groupingLimit: 4) }
            #expect(editor.board.items.count > 2, "it is in several drawings")
            await model.readHandwriting()
            #expect(model.find("hello").map(\.id) == [note] && readings.count == 1)
            editor.selection = [note]
            editor.move(by: Point(x: 40, y: 12))
            await model.readHandwriting()
            #expect(readings.count == 1)

            let next = editor.insert(.sticky(Sticky(frame: Rect(x: 600, y: 0, width: 100, height: 100), text: "Next")))
            editor.insert(
                .connector(
                    Connector(start: .init(item: note, point: .zero), end: .init(item: next, point: .zero, arrow: true))
                ))
            editor.selectAll()
            let pasteboard = FakePasteboard()
            await model.copyAsMermaid(to: pasteboard)
            guard case .text(let chart)? = pasteboard.things.first else {
                Issue.record("nothing was copied")
                return
            }
            #expect(chart.contains("HELLO") && chart.contains("Next"))
            await model.flush()
            model.query = "hello"
            await model.refresh()
            await model.inkText.indexing?.value
            await model.refresh()
            #expect(model.boards.count == 1, "in the library too")
            await model.close()
        }

        @Test func librarySearchFindsHandwritingWithoutReadingItAgainForEachLetter() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            let readings = Readings(model)
            await model.newBoard()
            let written = try #require(model.editor?.board.id)
            model.editor?.insert(.ink(write("HELLO")))
            await model.flush()
            await model.newBoard()
            await model.flush()

            func search(_ query: String) async -> [UUID] {
                model.query = query
                await model.refresh()
                await model.inkText.indexing?.value
                await model.refresh()
                return model.boards.map(\.id)
            }
            #expect(await search("hel") == [written])
            #expect(await search("hello") == [written])
            #expect(await search("zebra").isEmpty)
            #expect(readings.count == 1)

            try await model.encryptForTest(written)
            #expect(await search("hello").isEmpty, "a locked board gives nothing away")
            await model.close()
        }
    }
#endif
