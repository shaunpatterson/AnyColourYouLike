import AnyColourCore
import Foundation
import PencilKit
import Testing

@testable import AnyColourCanvas

/// Integration: what the app will do with a finished stroke, through to pixels after a relaunch.
@MainActor
@Test func capturedInkLooksTheSameAfterSaveAndReload() async throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
    defer { try? FileManager.default.removeItem(at: url) }

    let rect = CGRect(x: 0, y: 0, width: 100, height: 60)
    let points = [(10.0, 10.0), (50, 40), (90, 20)].map { x, y in
        PKStrokePoint(
            location: CGPoint(x: x, y: y), timeOffset: 0, size: CGSize(width: 5, height: 5),
            opacity: 1, force: 1, azimuth: 0.5, altitude: 1)
    }
    let written = PKDrawing(strokes: [
        PKStroke(
            ink: PKInk(.pen, color: .black),
            path: PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 0)))
    ])
    let board = Board(title: "Note", items: [Item(content: .ink(written.strokes.map(Stroke.init)))])
    try await BoardStore(url: url).save(board)

    let reloaded = try await BoardStore(url: url).load()
    guard case .ink(let strokes) = try #require(reloaded.items.first).content else {
        Issue.record("expected an ink item")
        return
    }
    let before = try #require(InkRenderer.image(written, in: rect, scale: 2)?.dataProvider?.data) as Data
    let after =
        try #require(
            InkRenderer.image(InkRenderer.drawing(strokes), in: rect, scale: 2)?.dataProvider?.data) as Data

    #expect(before.contains { $0 != 0 })
    #expect(zip(before, after).allSatisfy { abs(Int($0) - Int($1)) <= 4 })
}
