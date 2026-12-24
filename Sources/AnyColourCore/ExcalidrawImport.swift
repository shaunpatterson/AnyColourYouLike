import Foundation

/// Reads `.excalidraw` drawings.
public enum Excalidraw {
    /// The drawing, with its pictures still to be stored. Arrows stay attached to the shapes they were bound to.
    /// Elements that are deleted or malformed are left out.
    public static func drawing(from data: Data) throws -> ExcalidrawDrawing {
        try ImportLimit.check(data, limit: ImportLimit.bytesWithPictures)
        let file = try JSONDecoder().decode(File.self, from: data)
        guard file.type?.hasPrefix("excalidraw") ?? true else { throw InterchangeError.unrecognised }
        let elements = file.elements.all
        var files: [String: Data] = [:]
        // Files also hold on to pictures that have been deleted from the drawing.
        for name in Set(elements.filter { $0.type == "image" && $0.isDeleted != true }.compactMap(\.fileId)) {
            files[name] = file.files?.value?[name]?.value?.bytes
        }
        return ExcalidrawDrawing(elements, files: files)
    }

    private struct File: Decodable {
        var type: String?
        var elements: Elements
        var files: Lossy<[String: Lossy<ExcalidrawFile>]>?
    }

    /// Stops at the limit instead of decoding whatever a large file is padded with.
    private struct Elements: Decodable {
        var all: [ExcalidrawElement] = []

        init(from decoder: any Decoder) throws {
            var list = try decoder.unkeyedContainer()
            while !list.isAtEnd {
                guard list.currentIndex < ImportLimit.entries else { throw InterchangeError.tooLarge }
                if let element = try list.decode(Lossy<ExcalidrawElement>.self).value { all.append(element) }
            }
        }
    }
}

struct ExcalidrawElement: Decodable {
    struct Binding: Decodable { var elementId: String }
    /// Only whether it is present matters.
    struct Roundness: Decodable {}

    var id: String
    var type: String
    var x, y: Double
    var width, height, angle: Double?
    var isDeleted, locked: Bool?
    var strokeColor, backgroundColor, strokeStyle, link: String?
    var strokeWidth, opacity: Double?
    var roundness: Roundness?
    /// Deepest first.
    var groupIds: [String]?
    /// The frame it is in, and the title of a frame.
    var frameId, name: String?
    var text, originalText, textAlign, containerId: String?
    var fontSize: Double?
    var fontFamily: Int?
    /// Relative to `x` and `y`.
    var points: [[Double]]?
    var pressures: [Double]?
    var simulatePressure, elbowed: Bool?
    var seed: Double?
    var startBinding, endBinding: Binding?
    var startArrowhead, endArrowhead: String?
    /// The picture's entry in the drawing's `files`.
    var fileId: String?
    /// Across and down; negative is flipped.
    var scale: Lossy<[Double]>?
    var crop: Lossy<Crop>?

    var isFrame: Bool { type == "frame" || type == "magicframe" }
    var isLinear: Bool { type == "arrow" || type == "line" }
    var canHoldText: Bool { ["rectangle", "ellipse", "diamond", "stickynote"].contains(type) || isLinear }
    var words: String { ImportLimit.text(originalText ?? text ?? "") }

    var hasUsableGeometry: Bool {
        ImportLimit.allows(x, y, width ?? 0, height ?? 0, angle ?? 0)
            && (points ?? []).allSatisfy { $0.count >= 2 && ImportLimit.allows($0[0], $0[1]) }
    }
}
