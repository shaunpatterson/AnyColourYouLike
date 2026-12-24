import AnyColourCore
import SwiftUI

extension Ruling {
    var title: String {
        switch self {
        case .lined: "Lined"
        case .grid: "Grid"
        case .cornell: "Cornell"
        // From a newer version.
        default: "Other"
        }
    }
}

/// New pages, in the Insert menu. They are frames with the size of a sheet of paper.
struct PageItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        SubMenu("New Page", systemImage: "doc.plaintext") {
            for paper in PaperSize.pages {
                // A slide lies on its side, and paper stands.
                let lies = paper == .slide
                MenuCommand(paper.name) { add(paper, sideways: lies) }
                MenuCommand("\(paper.name) \(lies ? "Portrait" : "Landscape")") {
                    add(paper, sideways: !lies)
                }
            }
        }
    }

    private func add(_ paper: PaperSize, sideways: Bool) {
        // Pages belong together: the next one has the lines of the one it goes beside.
        let ruling = board.editor.framesInHand.last.flatMap(Page.init)?.ruling
        board.controller.addPage(paper, sideways: sideways, ruling: ruling, in: board.model.visibleRect)
        board.model.revealSelection()
    }
}

/// The size and lines of the selected frames, in the Frame submenu.
struct PageStyleItems: MenuContent {
    let editor: Editor

    var entries: [MenuEntry] {
        SubMenu("Page Size") {
            for paper in PaperSize.pages {
                MenuCommand(paper.name) { editor.setPage(paper, sideways: paper == .slide) }
            }
            MenuCommand("Turn Page") { editor.turnPages() }
        }
        SubMenu("Paper") {
            MenuCommand("Blank") { editor.setRuling(nil) }
            for ruling in Ruling.all {
                MenuCommand(ruling.title) { editor.setRuling(ruling) }
            }
        }
    }
}

/// The same in the inspector.
struct PagePickers: View {
    let editor: Editor

    /// What is drawn as a page, and `nil` for a frame of any other size.
    private var pages: [Page] { editor.selectedItems.compactMap(Page.init) }

    var body: some View {
        let chosen = pages
        SharedPicker("Size", Shared(chosen.map(\.paper)), options: [nil] + PaperSize.pages) { paper in
            paper?.name ?? "Custom"
        } set: { paper in
            if let paper { editor.setPage(paper, sideways: chosen.first?.isSideways ?? (paper == .slide)) }
        }
        .accessibilityIdentifier("pageSize")
        SharedToggle("Landscape", Shared(chosen.map(\.isSideways))) { _ in editor.turnPages() }
            .accessibilityIdentifier("pageLandscape")
        SharedPicker("Paper", Shared(chosen.map(\.ruling)), options: [nil] + Ruling.all) {
            $0?.title ?? "Blank"
        } set: {
            editor.setRuling($0)
        }
        .accessibilityIdentifier("pageRuling")
    }
}
