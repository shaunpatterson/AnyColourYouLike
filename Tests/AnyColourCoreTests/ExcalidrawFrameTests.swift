import Foundation
import Testing

@testable import AnyColourCore

struct ExcalidrawFrameTests {
    @Test func framesHoldWhatTheyHeld() throws {
        let data = Data(
            """
            {"type":"excalidraw","elements":[
            {"id":"a","type":"rectangle","x":20,"y":20,"width":50,"height":50,"frameId":"f"},
            {"id":"b","type":"ellipse","x":900,"y":20,"width":50,"height":50,"frameId":"gone"},
            {"id":"f","type":"frame","x":0,"y":0,"width":400,"height":300,"name":"Page 1"},
            {"id":"m","type":"magicframe","x":500,"y":0,"width":200,"height":300}]}
            """.utf8)
        let items = try Excalidraw.drawing(from: data).items().items
        #expect(items.map(\.isContainer) == [true, true, false, false], "frames are behind what is in them")
        #expect(items.map(\.text) == ["Page 1", "Frame", "", ""])
        #expect(items[2].meta.container == items[0].id && items[3].meta.container == nil)
        let editor = Editor(board: Board(title: "t"))
        editor.change { $0.items = items }
        editor.selection = [items[0].id]
        editor.move(by: Point(x: 0, y: 100))
        #expect(editor.item(items[2].id)?.frame.y == 120)
    }
}
