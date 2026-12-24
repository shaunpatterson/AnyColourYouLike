import Foundation
import Testing

@testable import AnyColourCore

private func connectors(_ items: [Item]) -> [Connector] {
    items.compactMap { if case .connector(let c) = $0.content { c } else { nil } }
}

private func item(_ items: [Item], saying text: String) throws -> Item {
    try #require(items.first { $0.text == text }, "nothing says \(text)")
}

// MARK: JSON Canvas

@Test func jsonCanvasRoundTripKeepsTextFramesConnectionsAndGroups() throws {
    let group = UUID()
    let a = Item(
        content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 200, height: 100), text: "one\n\"two\"")), group: group)
    let b = Item(
        content: .text(TextBox(frame: Rect(x: 400, y: 20, width: 160, height: 60), text: "plain")), group: group)
    let c = Item(
        content: .link(
            LinkCard(frame: Rect(x: 0, y: 300, width: 220, height: 80), url: "https://example.com/x", title: "x")))
    var line = Connector(
        start: .init(item: a.id, point: Point(x: 200, y: 50)),
        end: .init(item: b.id, point: Point(x: 400, y: 50), arrow: true), color: .red)
    line.label = "leads to"
    let loose = Connector(start: .init(point: .zero), end: .init(item: c.id, point: Point(x: 0, y: 300)))
    let board = Board(title: "t", items: [a, b, c, Item(content: .connector(line)), Item(content: .connector(loose))])

    let data = try JSONCanvas.export(board)
    let back = try JSONCanvas.items(from: data)

    let first = try item(back, saying: "one\n\"two\"")
    let second = try item(back, saying: "plain")
    #expect(first.frame == a.frame)
    #expect(second.frame == b.frame)
    #expect(try item(back, saying: "example.com https://example.com/x").frame == c.frame)
    #expect(first.group != nil && first.group == second.group)
    let lines = connectors(back)
    #expect(lines.count == 1, "a line with a loose end has no edge to become")
    let restored = try #require(lines.first)
    #expect(restored.start.item == first.id && restored.end.item == second.id)
    #expect(restored.start.point == Point(x: 200, y: 50) && restored.end.point == Point(x: 400, y: 50))
    #expect(!restored.start.arrow && restored.end.arrow)
    #expect(restored.label == "leads to")
    #expect(restored.color == .red)
    // Writing what was read gives the same canvas again, apart from identities.
    let again = try JSONCanvas.export(Board(title: "t", items: back))
    #expect(try shape(of: again) == shape(of: data))
}

/// Node types, frames and labels, without identifiers.
private func shape(of canvas: Data) throws -> [String] {
    let object = try #require(JSONSerialization.jsonObject(with: canvas) as? [String: [[String: Any]]])
    return (object["nodes"] ?? []).map { node in
        ["type", "x", "y", "width", "height", "text", "url", "label"].map { "\(node[$0] ?? "-")" }
            .joined(separator: " ")
    }.sorted()
}

@Test func jsonCanvasFromAnotherAppImportsGroupsFilesAndEdgeDefaults() throws {
    let data = Data(
        """
        {"nodes":[
        {"id":"g","type":"group","x":-20,"y":-40,"width":600,"height":300,"label":"Plan"},
        {"id":"n","type":"text","x":0,"y":0,"width":200,"height":100,"text":"# Head","color":"#00ff00"},
        {"id":"f","type":"file","x":300,"y":0,"width":200,"height":100,"file":"notes/a.md"},
        {"id":"js","type":"link","x":900,"y":0,"width":200,"height":100,"url":"javascript:alert(1)"}
        ],"edges":[{"id":"e","fromNode":"n","toNode":"f"}]}
        """.utf8)
    let items = try JSONCanvas.items(from: data)

    let frame = items[0]
    let label = try item(items, saying: "Plan")
    let note = try item(items, saying: "# Head")
    let file = try item(items, saying: "notes/a.md")
    #expect(frame.frame == Rect(x: -20, y: -40, width: 600, height: 300))
    #expect(Set([frame.group, label.group, note.group, file.group]).count == 1 && frame.group != nil)
    #expect(try item(items, saying: "javascript:alert(1)").group == nil)
    #expect(!items.contains { if case .link = $0.content { true } else { false } }, "unsafe link became a card")
    guard case .sticky(let sticky) = note.content else {
        Issue.record("not a sticky")
        return
    }
    #expect(sticky.color == RGBA(r: 0, g: 1, b: 0))
    let line = try #require(connectors(items).first)
    #expect(line.start.point == Point(x: 200, y: 50) && line.end.point == Point(x: 300, y: 50))
    #expect(!line.start.arrow && line.end.arrow)
}

// MARK: Excalidraw

private let drawing = Data(
    """
    {"type":"excalidraw","version":2,"elements":[
    {"id":"r","type":"rectangle","x":0,"y":0,"width":200,"height":100,"angle":0,"strokeColor":"#1e1e1e",
    "backgroundColor":"#ffc9c9","strokeWidth":2,"strokeStyle":"dashed","groupIds":["inner","outer"],
    "boundElements":[{"id":"rt","type":"text"},{"id":"a","type":"arrow"}],"roundness":{"type":3}},
    {"id":"rt","type":"text","x":50,"y":40,"width":100,"height":25,"containerId":"r","text":"Start\\nhere",
    "originalText":"Start here","fontSize":20,"textAlign":"center","strokeColor":"#e03131"},
    {"id":"e","type":"ellipse","x":400,"y":0,"width":100,"height":100,"angle":1.5,"groupIds":["outer"],
    "backgroundColor":"transparent","opacity":50},
    {"id":"d","type":"diamond","x":0,"y":300,"width":80,"height":80},
    {"id":"t","type":"text","x":300,"y":300,"width":90,"height":25,"text":"free","originalText":"free"},
    {"id":"a","type":"arrow","x":205,"y":50,"width":190,"height":0,"points":[[0,0],[190,0]],
    "startBinding":{"elementId":"rt","focus":0,"gap":5},"endBinding":{"elementId":"e","fixedPoint":[0,0.5]},
    "startArrowhead":null,"endArrowhead":"arrow"},
    {"id":"al","type":"text","x":0,"y":0,"width":30,"height":20,"containerId":"a","originalText":"next"},
    {"id":"l","type":"line","x":0,"y":500,"points":[[0,0],[100,0],[50,80],[0,0]],"backgroundColor":"#a5d8ff"},
    {"id":"f","type":"freedraw","x":10,"y":600,"points":[[0,0],[10,0],[20,0]],"angle":1.5707963267948966,
    "pressures":[],"simulatePressure":true,"strokeColor":"#2f9e44","strokeWidth":2},
    {"id":"gone","type":"rectangle","x":0,"y":0,"width":10,"height":10,"isDeleted":true}
    ]}
    """.utf8)

@Test func excalidrawDrawingImportsShapesTextAndAttachedArrows() throws {
    let items = try Excalidraw.drawing(from: drawing).items().items

    #expect(items.count == 7, "bound text joins its container and deleted elements are dropped")
    let box = try item(items, saying: "Start here")
    guard case .shape(let shape) = box.content else {
        Issue.record("not a shape")
        return
    }
    #expect(shape.kind == .roundedRectangle && shape.dash == .dashed)
    #expect(shape.fill == RGBA(r: 1, g: 201 / 255, b: 201 / 255))
    #expect(shape.textStyle.color == RGBA(r: 224 / 255, g: 49 / 255, b: 49 / 255))
    let circle = try #require(items.first { $0.rotation == 1.5 })
    #expect(circle.meta.opacity == 0.5 && circle.group == box.group && box.group != nil)
    _ = try item(items, saying: "free")
    let arrow = try #require(connectors(items).first)
    #expect(arrow.start.item == box.id, "bound to the label means bound to the shape")
    #expect(arrow.end.item == circle.id)
    #expect(!arrow.start.arrow && arrow.end.arrow)
    #expect(arrow.label == "next")

    // The arrow follows when the shape it points at is moved.
    let editor = Editor(board: Board(title: "t", items: items))
    editor.change { board in
        guard let i = board.items.firstIndex(where: { $0.id == circle.id }) else { return }
        board.items[i].frame = Rect(x: 400, y: 600, width: 100, height: 100)
    }
    #expect(try #require(connectors(editor.board.items).first).end.point.y > 500)
}

@Test func excalidrawLinesAndFreehandKeepTheirGeometry() throws {
    let items = try Excalidraw.drawing(from: drawing).items().items

    let outlines = items.compactMap { item in
        if case .shape(let s) = item.content, s.kind == .custom { s } else { nil }
    }
    let triangle = try #require(outlines.first)
    #expect(triangle.frame == Rect(x: 0, y: 500, width: 100, height: 80))
    #expect(triangle.path?.last == .close && triangle.fill != nil)
    let strokes = items.flatMap { item -> [Stroke] in
        if case .ink(let s) = item.content { s } else { [] }
    }
    let points = try #require(strokes.first).boardPoints
    // A quarter turn stands the horizontal scribble upright about its middle.
    #expect(points.map { $0.x.rounded() } == [20, 20, 20])
    #expect(points.map { $0.y.rounded() } == [590, 600, 610])
    #expect(strokes.first?.color == RGBA(r: 47 / 255, g: 158 / 255, b: 68 / 255))
}

// MARK: Hostile input

@Test(arguments: ["", "not json", "[1,2]", "{\"elements\":5}", "{\"elements\":[NaN]}", "{\"type\":\"other\"}"])
func excalidrawRejectsWhatIsNotADrawing(text: String) {
    #expect(throws: (any Error).self) { try Excalidraw.drawing(from: Data(text.utf8)) }
}

@Test func excalidrawSkipsBadElementsAndKeepsTheRest() throws {
    let data = Data(
        """
        {"elements":[
        {"type":"rectangle","x":0,"y":0,"width":10,"height":10},
        {"id":"s","type":"rectangle","x":"left","y":0,"width":10,"height":10},
        {"id":"h","type":"rectangle","x":1e300,"y":0,"width":10,"height":10},
        {"id":"w","type":"ellipse","x":0,"y":0,"width":1e12,"height":10},
        {"id":"p","type":"arrow","x":0,"y":0,"points":[[0],[1,1]]},
        {"id":"q","type":"freedraw","x":0,"y":0,"points":"many"},
        {"id":"u","type":"hologram","x":0,"y":0},
        null, 7, "element",
        {"id":"ok","type":"diamond","x":0,"y":0,"width":10,"height":10,"strokeColor":"#zzz","strokeWidth":-4,
        "link":"file:///etc/passwd","seed":-1},
        {"id":"ok","type":"ellipse","x":0,"y":0,"width":10,"height":10},
        {"id":"b","type":"arrow","x":0,"y":0,"points":[[0,0],[5,5]],"startBinding":{"elementId":"nobody"},
        "endBinding":{"elementId":"b"}}
        ]}
        """.utf8)
    let items = try Excalidraw.drawing(from: data).items().items

    #expect(items.count == 2)
    guard case .shape(let shape) = items[0].content else {
        Issue.record("diamond lost")
        return
    }
    #expect(shape.kind == .diamond && shape.stroke == .black && shape.lineWidth == 0.5)
    #expect(items[0].meta.link == nil)
    let line = try #require(connectors(items).first)
    #expect(line.start.item == nil && line.end.item == nil)
}

@Test func jsonCanvasSkipsBadNodesAndEdgesAndRejectsTheWrongShape() throws {
    let data = Data(
        """
        {"nodes":[
        {"type":"text","x":0,"y":0,"width":1,"height":1,"text":"no id"},
        {"id":"a","type":"text","x":0,"y":0,"width":"wide","height":1,"text":"bad width"},
        {"id":"b","type":"text","x":1e200,"y":0,"width":1,"height":1,"text":"far"},
        {"id":"c","type":"text","x":0,"y":0,"width":-5,"height":1,"text":"negative"},
        {"id":"d","type":"text","x":0,"y":0,"width":5,"height":5},
        {"id":"ok","type":"text","x":0,"y":0,"width":50,"height":50,"text":"kept","color":"99"}
        ],"edges":[
        {"id":"e","fromNode":"ok","toNode":"missing"},
        {"id":"f","fromNode":"ok"},
        {"id":"g","fromNode":"ok","toNode":"ok","fromSide":"inside"}
        ]}
        """.utf8)
    let items = try JSONCanvas.items(from: data)

    #expect(items.map(\.text) == ["kept", ""])
    #expect(connectors(items).count == 1)
    for wrong in ["", "[]", "{\"nodes\":{}}", "{\"nodes\":[1e999"] {
        #expect(throws: (any Error).self) { try JSONCanvas.items(from: Data(wrong.utf8)) }
    }
}

@Test func oversizedFilesAreRefusedBeforeParsing() {
    #expect(throws: InterchangeError.tooLarge) { try JSONCanvas.items(from: Data(count: 33 << 20)) }
    // Its pictures are inside the file, so an Excalidraw drawing may be larger.
    #expect(throws: InterchangeError.tooLarge) { try Excalidraw.drawing(from: Data(count: 129 << 20)) }
}
