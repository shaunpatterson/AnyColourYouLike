import Foundation

/// Drawings as other apps write them, with one of everything.
enum InterchangeSamples {
    /// As many groups inside each other as an import takes.
    static let crowded = Data(
        ("{\"nodes\":["
            + (0..<19_999).map { n in
                #"{"id":"\#(n)","type":"group","x":\#(n),"y":\#(n),"width":\#(60_000 - 2 * n),"height":90000}"#
            }
            .joined(separator: ",") + "]}").utf8)

    static let canvas = Data(
        """
        {"nodes":[{"id":"a","type":"text","x":0,"y":0,"width":200,"height":100,"text":"Hello","color":"3"},
        {"id":"b","type":"link","x":300,"y":0,"width":200,"height":60,"url":"https://example.com/"},
        {"id":"c","type":"file","x":0,"y":300,"width":120,"height":90,"file":"notes/a.md"},
        {"id":"d","type":"group","x":-40,"y":-40,"width":700,"height":500,"label":"All","color":"#ff8800"}],
        "edges":[{"id":"e","fromNode":"a","toNode":"b","fromSide":"right","toSide":"left","toEnd":"arrow","label":"to"},
        {"id":"f","fromNode":"c","toNode":"a"}]}
        """.utf8)

    static let excalidraw = Data(
        """
        {"type":"excalidraw","version":2,"elements":[
        {"id":"r","type":"rectangle","x":0,"y":0,"width":200,"height":100,"angle":0.4,"strokeColor":"#1e1e1e",
        "backgroundColor":"#ffc9c9","strokeWidth":2,"strokeStyle":"dashed","opacity":60,"roundness":{"type":3},
        "groupIds":["g"],"locked":false,"link":"https://example.com/"},
        {"id":"t","type":"text","x":20,"y":20,"width":90,"height":25,"text":"Hello","originalText":"Hello",
        "containerId":"r","fontSize":20,"fontFamily":1,"textAlign":"center"},
        {"id":"o","type":"ellipse","x":400,"y":0,"width":100,"height":100,"backgroundColor":"transparent"},
        {"id":"w","type":"arrow","x":200,"y":50,"width":200,"height":0,"points":[[0,0],[90,30],[200,0]],
        "startBinding":{"elementId":"r"},"endBinding":{"elementId":"o"},"endArrowhead":"arrow","roundness":{"type":2}},
        {"id":"l","type":"line","x":0,"y":300,"points":[[0,0],[90,30],[50,90],[0,0]],"backgroundColor":"#a5d8ff"},
        {"id":"f","type":"freedraw","x":300,"y":300,"points":[[0,0],[5,9],[20,20]],"pressures":[0.2,0.5,0.9],
        "simulatePressure":false,"seed":12345,"angle":1},
        {"id":"n","type":"text","x":0,"y":500,"width":120,"height":25,"text":"Loose words","fontFamily":3},
        {"id":"i","type":"image","x":500,"y":500,"width":64,"height":64,"fileId":"p","scale":[-1,1],
        "crop":{"x":2,"y":2,"width":20,"height":20,"naturalWidth":32,"naturalHeight":32}}],
        "files":{"p":{"mimeType":"image/png","dataURL":"data:image/png;base64,\(Pictures.png.base64EncodedString())"}}}
        """.utf8)
}
