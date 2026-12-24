import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourUI

/// The outline outside its panel: exported, and as VoiceOver has it on the canvas.
@MainActor
struct OutlineAppTests {
    private func withModel(_ body: @MainActor (AppModel, Editor) async throws -> Void) async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "e2e-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.newBoard()
        try await body(model, try #require(model.editor))
        await model.close()
    }

    private func note(_ text: String, _ x: Double, _ y: Double) -> Item.Content {
        .sticky(Sticky(frame: Rect(x: x, y: y, width: 100, height: 100), text: text))
    }

    private func arrow(_ from: UUID, _ to: UUID) -> Item.Content {
        .connector(Connector(start: .init(item: from, point: .zero), end: .init(item: to, point: .zero, arrow: true)))
    }

    private var stroke: Stroke {
        Stroke(
            inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
            points: [0.0, 40].map {
                StrokePoint(
                    x: 400 + $0, y: $0, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0,
                    altitude: 1, secondaryScale: 1, threshold: 0)
            })
    }

    @Test func theExportedOutlineSaysWhatHandwritingSays() async throws {
        try await withModel { model, editor in
            #expect(await model.export(.markdown, of: .board) == nil && model.error == "Nothing to export.")
            editor.rename("Plan")
            model.inkText.recognize = { _ in "buy milk" }
            editor.addStroke(stroke)
            let ink = editor.board.items[0].id
            let shop = editor.insert(note("Shop", 0, 0))
            editor.insert(arrow(shop, ink))
            let file = try #require(await model.export(.markdown, of: .board))
            #expect(
                try String(contentsOf: file.url, encoding: .utf8)
                    == "# Plan\n\n- Shop — leads to buy milk\n- buy milk\n")
        }
    }

    @Test func whatACoverHidesIsNamedNowhere() async throws {
        try await withModel { model, editor in
            let controller = try #require(model.controller)
            controller.viewport = Viewport()
            let question = editor.insert(note("Capital", 0, 0))
            let answer = editor.insert(note("Paris", 300, 0))
            editor.insert(arrow(question, answer))
            editor.select(answer)
            editor.coverSelection()
            let session = OutlineSession(controller: controller)
            @MainActor
            func said() -> String {
                session.refresh()
                let heard = CanvasElement.list(controller, size: CGSize(width: 900, height: 600), words: [:])
                return
                    (session.outline.rows.map(session.outline.spoken) + heard.map(\.label)
                    + heard.flatMap(\.actions).map(\.name)).joined(separator: "; ")
            }
            #expect(!said().contains("Paris") && said().contains("Capital"))
            session.query = "Paris"
            #expect(session.rows.isEmpty, "searching must not tell either")
            session.query = ""
            controller.openAllCovers()
            #expect(said().contains("leads to Paris"))
        }
    }

    @Test func voiceOverHearsWhereLinesLeadAndCanGoThere() async throws {
        try await withModel { model, editor in
            let controller = try #require(model.controller)
            controller.viewport = Viewport()
            let budget = editor.insert(note("Budget", 0, 0))
            let approval = editor.insert(note("Approval", 300, 0))
            let line = editor.insert(arrow(budget, approval))
            @MainActor
            func elements() -> [CanvasElement] {
                CanvasElement.list(controller, size: CGSize(width: 800, height: 600), words: [:])
            }
            #expect(
                elements().map(\.label) == [
                    "Sticky note, Budget, leads to Approval", "Arrow, from Budget to Approval",
                    "Sticky note, Approval, comes from Budget",
                ])
            let ways = elements().map { $0.actions.map(\.name).filter { $0.hasPrefix("Go to") } }
            #expect(ways == [["Go to Approval"], ["Go to Budget", "Go to Approval"], ["Go to Budget"]])
            #expect(controller.perform(.follow(item: approval, name: ""), on: line) && editor.selection == [approval])
            editor.setLocked(true)
            #expect(elements().last?.actions == [.duplicate, .follow(item: budget, name: "Go to Budget")])
            editor.setLocked(false)
            editor.delete()
            #expect(!controller.perform(.follow(item: approval, name: ""), on: line), "it is gone")
        }
    }

    @Test func rotorsGoFromAnyItemToTheNextOfAKind() async throws {
        try await withModel { _, editor in
            let first = editor.addFrame(Rect(x: 0, y: 0, width: 300, height: 300))
            editor.setText("Now", of: first)
            let inside = editor.insert(note("a", 50, 50))
            let second = editor.addFrame(Rect(x: 500, y: 0, width: 300, height: 300))
            editor.setText("Later", of: second)
            let line = editor.insert(arrow(inside, second))
            func next(_ rotor: CanvasRotor, _ id: UUID?, back: Bool, _ words: String) -> UUID? {
                rotor.next(after: id, back: back, matching: words, in: editor.outline)
            }
            #expect(next(.frames, nil, back: false, "") == first && next(.frames, nil, back: true, "") == second)
            #expect(next(.frames, inside, back: false, "") == second && next(.frames, inside, back: true, "") == first)
            #expect(next(.frames, second, back: false, "") == nil)
            #expect(next(.frames, nil, back: false, "late") == second)
            #expect(next(.lines, first, back: false, "") == line && next(.lines, line, back: false, "") == nil)
        }
    }

    @Test func aFrameComesIntoSightWithItsTitle() async throws {
        try await withModel { model, editor in
            model.viewSize = CGSize(width: 800, height: 600)
            let frame = editor.addFrame(Rect(x: 5_000, y: 5_000, width: 300, height: 300))
            model.bringIntoView(frame)
            #expect(model.visibleRect?.encloses(Rect(x: 5_000, y: 4_976, width: 300, height: 324)) == true)
            let seen = model.visibleRect
            model.revealSelection()
            #expect(model.visibleRect == seen, "it could be seen already")
            model.bringIntoView(UUID())
            #expect(model.visibleRect == seen)
        }
    }
}
