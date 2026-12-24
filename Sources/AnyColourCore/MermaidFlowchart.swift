import Foundation

/// A flowchart written in [Mermaid](https://mermaid.js.org/syntax/flowchart.html), as programmers and chatbots do.
public struct MermaidFlowchart: Equatable, Sendable {
    public enum Direction: String, Sendable { case down = "TB", up = "BT", right = "LR", left = "RL" }

    public struct Node: Equatable, Sendable {
        public enum Shape: Sendable {
            case box, rounded, stadium, subroutine, cylinder, circle, diamond, hexagon, leaning, trapezoid, flag
        }

        public var id: String
        public var text: String
        public var shape = Shape.box
        public var fill: RGBA?
        public var stroke: RGBA?
        public var color: RGBA?
        /// Where its subgraph is in `groups`.
        public var group: Int?
    }

    public struct Edge: Equatable, Sendable {
        public var from: String
        public var to: String
        public var text = ""
        public var startArrow = false
        public var endArrow = true
        public var isDotted = false
        public var isThick = false
        /// Only there to put things in order.
        public var isHidden = false
    }

    public struct Group: Equatable, Sendable {
        public var id: String
        public var title: String
        public var parent: Int?
    }

    public internal(set) var direction = Direction.down
    /// In the order they are first named.
    public internal(set) var nodes: [Node] = []
    public internal(set) var edges: [Edge] = []
    public internal(set) var groups: [Group] = []

    /// More than this is not a chart anyone reads, and laying it out would take long.
    static let nodeLimit = 1_000
    static let edgeLimit = 3_000
    static let groupLimit = 200
    private static let lengthLimit = 200_000

    /// `nil` when `text` is not a flowchart. It may be in a fence of three backticks, as chatbots write it.
    public init?(_ text: String) {
        guard text.utf8.count <= Self.lengthLimit else { return nil }
        var reader = MermaidReader()
        guard reader.read(text), !reader.chart.nodes.isEmpty else { return nil }
        self = reader.chart
    }

    init() {
        // Filled in by the reader.
    }
}
