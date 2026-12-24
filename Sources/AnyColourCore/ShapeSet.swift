import Foundation

/// Shapes in one file, for somebody else to add to theirs: `Name.acylshapes`.
///
///     {"format": "any-colour-you-like-shapes", "version": 1, "shapes": [{"id", "name", "contents": `ShapeContents`}]}
private struct ShapeSet: Codable {
    static let format = "any-colour-you-like-shapes"
    static let formatVersion = 1
    static let sizeLimit = 64 << 20

    struct Entry: Codable {
        var id: UUID
        var name: String
        var contents: ShapeContents
    }

    struct Header: Decodable {
        var format: String
        var version: Int
    }

    struct Received: Decodable { var shapes: [Lossy<Entry>] }

    var format = Self.format
    var version = Self.formatVersion
    var shapes: [Entry]
}

public extension ShapeShelf {
    /// How the shapes of a file fared.
    struct Arrivals: Equatable, Sendable {
        public var added = 0
        /// Were here already.
        public var known = 0
        public var unreadable = 0
    }

    static let fileExtension = "acylshapes"

    /// Some shapes as one file to give away.
    func export(_ shapes: [MyShape]) throws -> Data {
        var size = 0
        let entries = try shapes.map { shape in
            size += self.size(of: shape.file) ?? 0
            guard size <= ShapeSet.sizeLimit else { throw MyShapeError.setTooLarge }
            return ShapeSet.Entry(id: shape.id, name: shape.name, contents: try contents(of: shape))
        }
        let data = try ShapeContents.encoder.encode(ShapeSet(shapes: entries))
        guard data.count <= ShapeSet.sizeLimit else { throw MyShapeError.setTooLarge }
        return data
    }

    /// Adds the shapes of a file somebody else may have made.
    func add(from data: Data) throws -> Arrivals {
        let decoder = JSONDecoder()
        guard data.count <= ShapeSet.sizeLimit, CollaborationCheck.numbersAreBounded(data),
            let header = try? decoder.decode(ShapeSet.Header.self, from: data), header.format == ShapeSet.format,
            header.version == ShapeSet.formatVersion,
            let received = try? decoder.decode(ShapeSet.Received.self, from: data), !received.shapes.isEmpty
        else { throw MyShapeError.nothingToRead }
        var arrivals = Arrivals()
        for entry in received.shapes {
            guard let shape = entry.value, let contents = try? shape.contents.encoded(),
                MyShape.tidied(shape.name) != nil
            else {
                arrivals.unreadable += 1
                continue
            }
            if try add(contents, named: shape.name, as: shape.id) { arrivals.added += 1 } else { arrivals.known += 1 }
        }
        guard arrivals.unreadable < received.shapes.count else { throw MyShapeError.nothingToRead }
        return arrivals
    }
}
