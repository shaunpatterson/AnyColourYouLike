import Foundation

/// A frame seen as a page of paper.
public struct Page: Equatable, Sendable {
    /// `nil` for a frame of any other size.
    public let paper: PaperSize?
    public let isSideways: Bool
    public let ruling: Ruling?

    public init?(_ item: Item) {
        guard item.isContainer, case .shape(let shape) = item.content else { return nil }
        paper = PaperSize.pages.first { $0.orientation(of: shape.frame) != nil }
        (isSideways, ruling) = (shape.frame.width > shape.frame.height, shape.ruling)
    }
}

public extension Editor {
    /// Puts a page of paper on the board and selects it. It has no fill, so that it prints as white paper.
    @discardableResult
    func addPage(_ paper: PaperSize, sideways: Bool, ruling: Ruling?, at corner: Point) -> UUID {
        addFrame(paper.rect(sideways: sideways).offsetBy(corner), around: [], named: "Page", fill: nil, ruling: ruling)
    }

    /// Gives the selected frames the size of a page, from their top left corner. What is in them stays where it is.
    func setPage(_ paper: PaperSize, sideways: Bool) {
        changeFrames { shape in
            let page = paper.rect(sideways: sideways)
            (shape.frame.width, shape.frame.height) = (page.width, page.height)
        }
    }

    /// Turns the selected frames on their side, or upright again.
    func turnPages() {
        changeFrames { ($0.frame.width, $0.frame.height) = ($0.frame.height, $0.frame.width) }
    }

    func setRuling(_ ruling: Ruling?) { changeFrames { $0.ruling = ruling } }

    private func changeFrames(_ edit: (inout Shape) -> Void) {
        let ids = Set(selectedItems.filter { $0.isContainer && board.isEditable($0) }.map(\.id))
        guard !ids.isEmpty else { return }
        change { board in
            for i in board.items.indices where ids.contains(board.items[i].id) {
                guard case .shape(var shape) = board.items[i].content else { continue }
                edit(&shape)
                board.items[i].content = .shape(shape)
            }
        }
    }
}
