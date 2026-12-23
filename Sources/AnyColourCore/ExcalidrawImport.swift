import Foundation

/// Reads `.excalidraw` drawings.
public enum Excalidraw {
    /// The drawing as new board items, back to front. Arrows stay attached to the shapes they were bound to.
    /// Images and frames are left out; so is any element that is deleted or malformed.
    public static func items(from data: Data) throws -> [Item] {
        try ImportLimit.check(data)
        let file = try JSONDecoder().decode(File.self, from: data)
        guard file.type?.hasPrefix("excalidraw") ?? true else { throw InterchangeError.unrecognised }
        guard file.elements.count <= ImportLimit.entries else { throw InterchangeError.tooLarge }
        return ExcalidrawImporter(file.elements.compactMap(\.value)).items()
    }

    private struct File: Decodable {
        var type: String?
        var elements: [Lossy<ExcalidrawElement>]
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

    var isLinear: Bool { type == "arrow" || type == "line" }
    var canHoldText: Bool { ["rectangle", "ellipse", "diamond", "stickynote"].contains(type) || isLinear }
    var words: String { ImportLimit.text(originalText ?? text ?? "") }

    var hasUsableGeometry: Bool {
        ImportLimit.allows(x, y, width ?? 0, height ?? 0, angle ?? 0)
            && (points ?? []).allSatisfy { $0.count >= 2 && ImportLimit.allows($0[0], $0[1]) }
    }
}
