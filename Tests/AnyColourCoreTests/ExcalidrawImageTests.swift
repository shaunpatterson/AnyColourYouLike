import Foundation
import Testing

@testable import AnyColourCore

/// A drawing with one image element per string of extra fields, all showing the file `f`.
private func drawing(_ images: [String], files: String = #"{"f":{"dataURL":"data:image/png;base64,AAEC"}}"#) -> Data {
    let elements = images.enumerated().map { index, fields in
        #"{"id":"i\#(index)","type":"image","x":10,"y":20,"width":300,"height":200,"fileId":"f"\#(fields)}"#
    }
    return Data(#"{"type":"excalidraw","elements":[\#(elements.joined(separator: ","))],"files":\#(files)}"#.utf8)
}

private func pictures(_ data: Data) throws -> [(item: Item, picture: Picture)] {
    try Excalidraw.drawing(from: data).items(placing: ["f": "asset"]).items.compactMap { item in
        if case .picture(let picture) = item.content { (item, picture) } else { nil }
    }
}

@Test func imagesKeepTheirPlaceTurnFlipAndCrop() throws {
    let crop = #"{"x":50,"y":0,"width":100,"height":100,"naturalWidth":200,"naturalHeight":400}"#
    let data = drawing([#","angle":0.5,"scale":[-1,1],"crop":\#(crop),"opacity":40"#, #","scale":[1,-1],"crop":null"#])
    #expect(try Excalidraw.drawing(from: data).files == ["f": Data([0, 1, 2])])
    let placed = try pictures(data)

    let first = try #require(placed.first)
    #expect(first.picture.frame == Rect(x: 10, y: 20, width: 300, height: 200))
    #expect(first.picture.asset == "asset")
    #expect(first.item.rotation == 0.5 && first.item.meta.opacity == 0.4)
    #expect(first.picture.flipHorizontal == true && first.picture.flipVertical != true)
    #expect(first.picture.crop == Rect(x: 0.25, y: 0, width: 0.5, height: 0.25))
    let second = try #require(placed.last)
    #expect(second.picture.flipHorizontal != true && second.picture.flipVertical == true)
    #expect(second.picture.crop == Rect(x: 0, y: 0, width: 1, height: 1))
}

@Test(arguments: [
    #""all""#, #"{"x":0}"#, #"{"x":0,"y":0,"width":10,"height":10,"naturalWidth":0,"naturalHeight":0}"#,
    #"{"x":500,"y":0,"width":10,"height":10,"naturalWidth":100,"naturalHeight":100}"#,
    #"{"x":0,"y":0,"width":-5,"height":10,"naturalWidth":100,"naturalHeight":100}"#,
])
func aSenselessCropShowsTheWholePicture(crop: String) throws {
    let placed = try pictures(drawing([#","crop":\#(crop),"scale":"big""#]))
    #expect(placed.map(\.picture.crop) == [Rect(x: 0, y: 0, width: 1, height: 1)])
}

@Test func aCropReachingPastTheEdgeStopsThere() throws {
    let crop = #"{"x":-50,"y":50,"width":100,"height":100,"naturalWidth":100,"naturalHeight":100}"#
    #expect(
        try pictures(drawing([#","crop":\#(crop)"#])).map(\.picture.crop) == [
            Rect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        ])
}

@Test(arguments: [
    "{}", "[]", "7", #"{"f":null}"#, #"{"f":{"dataURL":5}}"#, #"{"f":{"dataURL":"https://example.com/a.png"}}"#,
    #"{"f":{"dataURL":"data:image/png;base64,"}}"#, #"{"f":{"dataURL":"data:image/png;base64,@@@"}}"#,
    #"{"f":{"dataURL":"data:image/png,plain"}}"#,
])
func aBadFileEntryLosesOnlyItsPicture(files: String) throws {
    let text = #"{"id":"t","type":"text","x":0,"y":0,"width":90,"height":25,"text":"kept"}"#
    let image = #"{"id":"i","type":"image","x":0,"y":0,"width":9,"height":9,"fileId":"f"}"#
    let data = Data(#"{"elements":[\#(image),\#(text)],"files":\#(files)}"#.utf8)
    let read = try Excalidraw.drawing(from: data)
    #expect(read.files.isEmpty)
    let (items, skipped) = read.items()
    #expect(items.map(\.text) == ["kept"] && skipped == 1)
}

@Test func anImageTooLargeToTakeIsNotDecoded() throws {
    let entry = #"{"f":{"dataURL":"data:image/png;base64,\#(String(repeating: "AAAA", count: 7 << 20))"}}"#
    let read = try Excalidraw.drawing(from: drawing([""], files: entry))
    #expect(read.files.isEmpty && read.items().skipped == 1)
}

@Test func deletedImagesAreNeitherReadNorCounted() throws {
    let read = try Excalidraw.drawing(from: drawing([#","isDeleted":true"#]))
    #expect(read.files.isEmpty)
    let (items, skipped) = read.items()
    #expect(items.isEmpty && skipped == 0)
}

@Test func imagesWithNoSizeOrFileAreCounted() throws {
    let data = Data(
        """
        {"elements":[
        {"id":"a","type":"image","x":0,"y":0,"width":0,"height":9,"fileId":"f"},
        {"id":"b","type":"image","x":0,"y":0,"width":9,"height":9,"fileId":null},
        {"id":"c","type":"image","x":1e300,"y":0,"width":9,"height":9,"fileId":"f"},
        {"id":"d","type":"image","x":0,"y":0,"width":9,"height":9,"fileId":"f"}
        ]}
        """.utf8)
    let (items, skipped) = try Excalidraw.drawing(from: data).items(placing: ["f": "asset"])
    #expect(items.count == 1 && skipped == 3)
}

@Test func anArrowLetsGoOfAPictureLeftOut() throws {
    let data = Data(
        """
        {"elements":[
        {"id":"i","type":"image","x":0,"y":0,"width":100,"height":100,"fileId":"f"},
        {"id":"r","type":"rectangle","x":300,"y":0,"width":100,"height":100},
        {"id":"a","type":"arrow","x":100,"y":50,"points":[[0,0],[200,0]],
        "startBinding":{"elementId":"i"},"endBinding":{"elementId":"r"}}
        ]}
        """.utf8)
    func arrow(_ items: [Item]) throws -> Connector {
        try #require(items.lazy.compactMap { if case .connector(let line) = $0.content { line } else { nil } }.first)
    }
    let read = try Excalidraw.drawing(from: data)
    let without = read.items().items
    let loose = try arrow(without)
    #expect(loose.start.item == nil && loose.start.point == Point(x: 100, y: 50))
    #expect(loose.end.item == without.first?.id)
    let with = read.items(placing: ["f": "asset"]).items
    #expect(try arrow(with).start.item == with.first?.id)
}

@Test func aDrawingPaddedWithElementsIsRefused() {
    let data = Data(#"{"elements":[\#(String(repeating: "0,", count: ImportLimit.entries))0]}"#.utf8)
    #expect(throws: InterchangeError.tooLarge) { try Excalidraw.drawing(from: data) }
}
