import Foundation
import Testing

@testable import AnyColourCore

struct GraphTests {
    private func scale(_ formulas: String..., graph: Graph = Graph()) throws -> GraphScale {
        GraphScale(graph, try formulas.map { try Equation($0) }, width: 400, height: 300)
    }

    // MARK: What is shown

    @Test func theAxesFitTheCurves() throws {
        #expect(try scale("x^2").words == "x from −10 to 10, y from 0 to 120")
        #expect(try scale("sin x").words == "x from −10 to 10, y from −1.5 to 1.5")
        #expect(try scale("5").y == GraphSpan(0, 6))
        #expect(try scale("sin x", "x").y == GraphSpan(-15, 15))
        // Curves without an end do not squash the rest flat.
        #expect(try scale("1/x").y.to < 10 && scale("tan x").y.to < 50)
        let chosen = Graph(x: GraphSpan(0, 1), y: GraphSpan(2, 3))
        #expect(try scale("x", graph: chosen).words == "x from 0 to 1, y from 2 to 3")
    }

    @Test(arguments: ["sqrt(-1)", "10^300", "10^300 x", "x^99", "1/0", "10^-300", "10^13 + x"])
    func theAxesMakeSenseWhateverIsDrawn(formula: String) throws {
        let y = try scale(formula).y
        #expect(y.to > y.from && y.to.isFinite)
    }

    @Test func numbersAlongAnAxisAreRound() throws {
        func words(_ from: Double, _ to: Double, _ count: Double = 8) throws -> [String] {
            GraphScale.ticks(on: try #require(GraphSpan(from, to)), atMost: count).map(\.words)
        }
        #expect(try words(-10, 10) == ["−10", "−5", "0", "5", "10"])
        #expect(try words(0, 1, 5) == ["0", "0.2", "0.4", "0.6", "0.8", "1.0"])
        #expect(try words(-0.3, 0.3, 6) == ["−0.3", "−0.2", "−0.1", "0", "0.1", "0.2", "0.3"])
        #expect(try words(0.13, 7.2, 4) == ["2", "4", "6"])
        #expect(try words(0, 3e6, 4) == ["0", "1×10⁶", "2×10⁶", "3×10⁶"])
        #expect(try words(0, 2e-7, 4) == ["0", "0.5×10⁻⁷", "1.0×10⁻⁷", "1.5×10⁻⁷", "2.0×10⁻⁷"])
        #expect(try words(-1e9, 1e9, 1e9).count < 50 && words(0, 1, -3).count < 9)
    }

    @Test func aNumberIsWrittenAsItIsTyped() {
        #expect(
            [-10, 0.5, 1_200_000, 0, 1e-9, 2.0 / 3].map { GraphScale.words(for: $0) }
                == ["−10", "0.5", "1200000", "0", "0.000000001", "0.6667"])
        #expect(GraphScale.words(for: 2 * .pi, digits: 12) == "6.283185307")
        #expect(GraphScale.words(for: 12_345) == "12345" && GraphScale.words(for: .nan) == "0")
    }

    // MARK: Keeping it

    private static let kept = Shape(
        Graph(x: GraphSpan(-5, 5), y: nil, colors: [nil, .red]), of: ["y = sin(x)", "x^2 + y^2 = 9"],
        in: Rect(x: 1, y: 2, width: 480, height: 360))

    @Test func aGraphIsKeptOnDisk() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        let board = Board(title: "t", items: [Item(content: .shape(Self.kept))])
        try await BoardStore(url: url).save(board)
        #expect(try await BoardStore(url: url).load() == board)
    }

    @Test func anOlderVersionShowsABoxWithTheFormulas() throws {
        struct OldShape: Decodable {
            let kind: Shape.Kind
            let text: String
            let fill: RGBA?
        }
        let old = try JSONDecoder().decode(OldShape.self, from: JSONEncoder().encode(Self.kept))
        #expect(old.kind == .rectangle && old.text == "y = sin(x)\nx^2 + y^2 = 9" && old.fill == .white)
        #expect(
            try JSONDecoder().decode(Shape.self, from: JSONEncoder().encode(Shape(kind: .star, frame: .everywhere)))
                .plot == nil)
    }

    @Test(arguments: [
        "5", "\"graph\"", "[]", "{}", #"{"x":"wide","y":[1],"colors":{}}"#, #"{"x":{"from":5,"to":-5}}"#,
        #"{"x":{"from":1e300,"to":1e301},"y":{"from":1,"to":1}}"#, #"{"x":{"from":3},"colors":[1,2]}"#,
        #"{"y":{"from":1,"to":1.0000000001}}"#,
    ])
    func aGraphThatMakesNoSenseIsAnAutomaticOne(json: String) throws {
        var stored = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(Self.kept)) as? [String: Any])
        stored["graph"] = try JSONSerialization.jsonObject(with: Data(json.utf8), options: .fragmentsAllowed)
        let shape = try JSONDecoder().decode(Shape.self, from: JSONSerialization.data(withJSONObject: stored))
        #expect(shape.plot == Graph() && shape.formulas.count == 2)
    }

    /// Boards with larger numbers in them are refused, and then nothing on the board would be saved any more.
    @Test(arguments: [1e9, 1e11, 1e12])
    func anAxisThatCanBeChosenCanBeSaved(end: Double) throws {
        guard let span = GraphSpan(-end, end) else { return }
        let shape = Shape(Graph(x: span), of: ["x"], in: Rect(x: 0, y: 0, width: 300, height: 200))
        #expect(BoardStore.isBounded(try JSONEncoder().encode(shape)))
    }

    @Test func noAxisCanBeMadeOfWhatIsNotANumber() {
        for (a, b) in [(Double.nan, 1.0), (1, .nan), (-.infinity, 1), (0, .infinity), (1, 1), (2, 1), (1e13, 2e13)] {
            #expect(GraphSpan(a, b) == nil)
        }
    }

    @Test func onlyTheFirstFormulasOfAnEndlessTextAreRead() {
        #expect(Graph.formulas(in: "\n x \n\n y = 2 \n") == ["x", "y = 2"])
        #expect(Graph.formulas(in: String(repeating: "x\n", count: 100_000)).count == Graph.curveLimit)
        #expect(Graph.formulas(in: String(repeating: "é", count: 1_000_000)).count == 1)
        let many = Graph(colors: Array(repeating: .red, count: 9))
        #expect(many.color(of: 5) == .red && Graph().color(of: 0) != Graph().color(of: 1))
    }

    // MARK: On the board

    private let controller = CanvasController(editor: Editor(board: Board(title: "t")))
    private let view = Rect(x: 0, y: 0, width: 1_000, height: 800)

    private func add(_ formulas: String...) throws -> UUID {
        controller.askForGraph()
        controller.answer(try #require(controller.graphRequest), with: Graph(), of: formulas, in: view)
        controller.graphRequest = nil
        return try #require(controller.editor.selection.first)
    }

    @Test func aDoubleTapAsksForTheFormulasAndOneUndoPutsThemBack() throws {
        let id = try add("y = x")
        let before = try #require(controller.editor.item(id))
        #expect(before.frame.center == view.center && before.kindName == "Graph")
        controller.doubleClick(at: Point(x: 500, y: 400))
        let request = try #require(controller.graphRequest)
        #expect(request.item == id && request.shape == before.plot && controller.editingItem == nil)
        controller.answer(request, with: Graph(x: GraphSpan(0, 1)), of: ["y = x^2", "y = 3"], in: view)
        #expect(controller.editor.item(id)?.text == "y = x^2\ny = 3")
        #expect(controller.editor.item(id)?.plot?.plot?.x == GraphSpan(0, 1))
        controller.editor.undo()
        #expect(controller.editor.item(id) == before)
        controller.graphRequest = nil
        controller.isReading = true
        controller.doubleClick(at: Point(x: 500, y: 400))
        #expect(controller.graphRequest == nil && controller.editor.board.items.count == 1)
    }

    @Test func returnOpensAGraphAndALockedOneStaysAsItIs() throws {
        let id = try add("y = x")
        #expect(controller.press(.enter, in: view) && controller.graphRequest?.item == id)
        controller.graphRequest = nil
        controller.editor.setLocked(true)
        controller.askForGraph(in: id)
        #expect(controller.graphRequest == nil)
    }

    @Test func aSecondGraphGoesBesideTheFirst() throws {
        let (first, second) = (try add("y = x"), try add("y = 2x"))
        let frames = [first, second].compactMap { controller.editor.item($0)?.frame }
        #expect(frames.count == 2 && !frames[0].intersects(frames[1]))
        #expect(controller.editor.find("2X").map(\.id) == [second])
        let outline = controller.outline
        #expect(outline.name(of: second) == "y = 2x" && outline.kindName(of: second) == "Graph")
        #expect(outline.matches("2x").map(\.id) == [second])
    }

    @Test func aGraphIsNotAStyleForShapes() throws {
        let id = try add("y = x")
        let graph = try #require(controller.editor.item(id)?.content)
        controller.styles.remember(graph)
        #expect(controller.styles == InsertStyles())
        #expect(controller.editor.assistantNotes.isEmpty)
    }
}
