import AnyColourCanvas
import AnyColourCore
import Foundation
import FoundationModels

@Generable
struct GeneratedBlock {
    @Generable
    enum Form { case oval, box, triangle, cone, dome }

    @Generable
    enum Size { case tiny, small, medium, large, full }

    @Generable
    enum Across { case farLeft, left, centre, right, farRight }

    @Generable
    enum Down { case top, upper, middle, lower, bottom }

    @Guide(description: "A real part of the object")
    var part: String
    var form: Form
    var width: Size
    var height: Size
    var across: Across
    var down: Down
}

@Generable
struct GeneratedSilhouette {
    @Guide(description: "The parts seen from the side, main part first", .count(1...7))
    var blocks: [GeneratedBlock]
}

/// Draws with Apple's on-device model. Nothing leaves the device.
///
/// Asked for the points of an outline, the model gives a square, whatever the object. It can say which parts an
/// object has and roughly where they go, so it is asked for that, and the outline is drawn round the parts.
struct OnDeviceShapeModel: ShapeOutlineModel {
    private static let instructions = """
        You describe the silhouette of an object, seen from its most recognisable side, as a few solid blocks. \
        Each block has a form, a width, a height and a place. Choose sizes that match the real object: a pole is \
        tiny in width and large in height. A cone is a triangle pointing down.

        snowman: body oval large/medium centre bottom; chest oval medium/medium centre middle; \
        head oval small/small centre top.
        table: top box full/tiny centre upper; left leg box tiny/large farLeft lower; \
        right leg box tiny/large farRight lower.
        mushroom: cap dome full/medium centre top; stalk box small/medium centre bottom.
        """

    var unavailableReason: String? { OnDeviceAssistant().unavailableReason }

    func outline(of description: String) async throws -> [PathElement] {
        do {
            let session = LanguageModelSession(instructions: Self.instructions)
            let silhouette = try await session.respond(to: description, generating: GeneratedSilhouette.self).content
            return Self.outline(of: silhouette)
        } catch let error as LanguageModelSession.GenerationError {
            throw OnDeviceAssistant.explain(error)
        }
    }

    static func outline(of silhouette: GeneratedSilhouette) -> [PathElement] {
        AnyColourCore.Shape.outline(uniting: silhouette.blocks.map(\.shape))
    }
}

private extension GeneratedBlock {
    /// Half an ellipse, flat side down.
    static let dome: [PathElement] = [
        .move(x: 0, y: 1), .cubic(c1x: 0, c1y: 0.45, c2x: 0.22, c2y: 0, x: 0.5, y: 0),
        .cubic(c1x: 0.78, c1y: 0, c2x: 1, c2y: 0.45, x: 1, y: 1), .close,
    ]

    /// The block in the unit square.
    var shape: AnyColourCore.Shape {
        let frame = Rect(
            x: across.fraction * (1 - width.fraction), y: down.fraction * (1 - height.fraction),
            width: width.fraction, height: height.fraction)
        switch form {
        case .oval: return Shape(kind: .ellipse, frame: frame)
        case .box: return Shape(kind: .rectangle, frame: frame)
        case .triangle: return Shape(kind: .triangle, frame: frame)
        case .cone:
            var cone = Shape(kind: .triangle, frame: frame)
            cone.flipVertical = true
            return cone
        case .dome: return Shape(kind: .custom, frame: frame, path: Self.dome)
        }
    }
}

private extension GeneratedBlock.Size {
    var fraction: Double {
        switch self {
        case .tiny: 0.12
        case .small: 0.28
        case .medium: 0.48
        case .large: 0.72
        case .full: 1
        }
    }
}

private extension GeneratedBlock.Across {
    var fraction: Double {
        switch self {
        case .farLeft: 0
        case .left: 0.25
        case .centre: 0.5
        case .right: 0.75
        case .farRight: 1
        }
    }
}

private extension GeneratedBlock.Down {
    var fraction: Double {
        switch self {
        case .top: 0
        case .upper: 0.25
        case .middle: 0.5
        case .lower: 0.75
        case .bottom: 1
        }
    }
}
