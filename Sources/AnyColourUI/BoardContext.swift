import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// The open board and its panels, for the menus shared by the toolbar, the tool strip and the menu bar.
@MainActor
struct BoardContext {
    let model: AppModel
    let controller: CanvasController
    let assistant: AssistantSession
    let panels: BoardPanels

    var editor: Editor { controller.editor }

    /// Writes the board, or part of it, to a file and asks where to put it.
    func export(_ format: ExportFormat, of scope: ExportScope) {
        Task {
            guard let made = await model.export(format, of: scope) else { return }
            panels.save(made, as: format.type)
        }
    }

    /// Makes a web page of the board, or of part of it, and shows what it comes to before it is saved.
    func exportWebPage(of scope: ExportScope) {
        Task {
            guard let page = await model.webPage(of: scope) else { return }
            panels.webPage = page
            panels.sheet = .webPage
        }
    }

    /// Goes on with what was chosen in a sheet, once that is gone: the system's panels cannot open while it closes.
    func sheetClosed() {
        panels.keys = nil
        if let session = panels.printing {
            panels.printing = nil
            Task {
                guard let file = await model.printedFile(session) else { return }
                Printing.present(file, named: editor.title, on: session.paper)
            }
        }
        if let page = panels.webPage {
            panels.webPage = nil
            if page.ending == .save, let file = page.file {
                panels.save(file, as: .html)
            } else {
                page.discard()
                if page.ending == .pdf { export(.pdf, of: page.scope) }
            }
        }
    }

    /// Changes tool, which ends any typing.
    func choose(_ tool: Tool) {
        controller.editingItem = nil
        controller.tool = tool
    }
}

extension BoardContext: @MainActor Equatable {
    /// Every part is an object, so an update that keeps them all is no news to the menu bar.
    static func == (a: Self, b: Self) -> Bool {
        a.model === b.model && a.controller === b.controller && a.assistant === b.assistant && a.panels === b.panels
    }
}

extension FocusedValues {
    /// The board in the window in front, for the menu bar.
    @Entry var board: BoardContext?
}
