import Foundation

public extension Shape.Kind {
    /// "roundedRectangle" as people read it: "Rounded Rectangle".
    var name: String {
        rawValue.reduce(into: "") { result, c in
            if c.isUppercase { result += " " }
            result.append(result.isEmpty ? Character(c.uppercased()) : c)
        }
    }
}

public extension Item {
    /// What sort of thing it is, for people who cannot see it.
    var kindName: String {
        switch content {
        case .ink: "Drawing"
        case .shape(let shape) where shape.container == true: "Frame"
        case .shape(let shape) where shape.graph != nil: "Graph"
        case .shape(let shape): shape.kind == .custom ? "Shape" : shape.kind.name
        case .sticky: "Sticky note"
        case .text: "Text box"
        case .picture(let picture): picture.page.map { "PDF page \($0)" } ?? "Picture"
        case .connector(let line): line.start.arrow || line.end.arrow ? "Arrow" : "Line"
        case .table(let table): "Table, \(table.rows) rows, \(table.columns) columns"
        case .link: "Link"
        case .file: "File"
        case .board: "Linked board"
        }
    }

    /// The words `Editor.setText` changes, or `nil` for what has none of its own, or several, as a table has.
    internal var ownWords: String? {
        switch content {
        case .ink, .picture, .table: nil
        case .link(let card): card.title
        case .shape, .sticky, .text, .connector, .file, .board: text
        }
    }

    /// Whether lines can be attached to it.
    internal var takesLines: Bool {
        switch content {
        case .shape, .sticky, .text, .picture, .table, .link, .file, .board: true
        case .ink, .connector: false
        }
    }
}
