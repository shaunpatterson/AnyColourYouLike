import Foundation

/// Asks for the formulas of a graph.
public struct GraphRequest: Identifiable {
    public let id = UUID()
    /// The graph to change; `nil` for a new one.
    public let item: UUID?
    /// What is there to begin with.
    public let shape: Shape
}

public extension CanvasController {
    private static let graphSize = Rect(x: 0, y: 0, width: 480, height: 360)

    /// Asks for a new graph, perhaps of formulas that are already written somewhere.
    func askForGraph(of formulas: [String] = []) {
        guard !isReading else { return }
        graphRequest = GraphRequest(item: nil, shape: Shape(Graph(), of: formulas, in: Self.graphSize))
    }

    /// Asks how to change a graph.
    func askForGraph(in id: UUID) {
        guard !isReading, let item = editor.item(id), let shape = item.plot, editor.board.isEditable(item)
        else { return }
        editingItem = nil
        graphRequest = GraphRequest(item: id, shape: shape)
    }

    /// Puts the graph asked for on the board, beside the selection or in the middle of `view`, or changes the one that
    /// is there. Of a graph that is there only what it shows changes, wherever it has been moved meanwhile.
    func answer(_ request: GraphRequest, with graph: Graph, of formulas: [String], in view: Rect?) {
        guard !formulas.isEmpty else { return }
        guard let id = request.item else {
            _ = add(.shape(Shape(graph, of: formulas, in: Self.graphSize)), size: Self.graphSize, in: view)
            return
        }
        editor.update(id) { content in
            guard case .shape(var shape) = content else { return }
            shape.text = formulas.joined(separator: "\n")
            shape.graph = graph
            content = .shape(shape)
        }
    }
}
