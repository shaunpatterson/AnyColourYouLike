import Foundation

extension SequenceMaker {
    // MARK: Blocks

    mutating func reach(_ a: Double, _ b: Double) {
        guard !blocks.isEmpty else { return }
        let i = blocks.count - 1
        blocks[i].left = min(blocks[i].left, a, b)
        blocks[i].right = max(blocks[i].right, a, b)
    }

    static func height(ofTag words: String) -> Double {
        size(of: words, in: Size.widestTag, Size.tag).height + 10
    }

    mutating func open(_ block: SequenceDiagram.Block, _ words: String, _ step: Int) {
        y += 8
        blocks.append(OpenBlock(block: block, step: step, top: y, words: words))
        y += block == .rect ? 6 : Self.height(ofTag: block.tag(words)) + 6
        lastLine = nil
    }

    mutating func branch(_ words: String, _ step: Int) {
        guard let last = blocks.indices.last else { return }
        y += 6
        blocks[last].rules.append((step, y))
        y += Self.height(ofTag: blocks[last].block.tag(branch: words)) + 6
        lastLine = nil
    }

    mutating func closeBlock() {
        guard var block = blocks.popLast() else { return }
        if !block.left.isFinite {
            (block.left, block.right) = (columns.x.first ?? 0, columns.x.last ?? 0)
        }
        // Clear of the arrows, and of the frames of blocks inside.
        let (left, bottom) = (block.left - 22, y + 4)
        var right = block.right + 22
        let look = theme.block
        func tag(_ words: String, _ top: Double, _ step: Int) -> SequencePiece {
            let size = Self.size(of: words, in: Size.widestTag, Size.tag)
            let width = (size.width + 2 * Size.inset + 6).rounded(.up)
            right = max(right, left + width + 12)
            var shape = Shape(
                kind: .rectangle, frame: Rect(x: left, y: top, width: width, height: size.height + 10),
                fill: look.fill, stroke: look.stroke, lineWidth: 1, text: words, textStyle: Size.tag)
            shape.textStyle.color = look.text
            return .init(key: SequencePiece.key(step: step, "tag"), content: .shape(shape))
        }
        var labels: [SequencePiece] = []
        if block.block != .rect {
            labels = [tag(block.block.tag(block.words), block.top, block.step)]
            for (i, rule) in block.rules.enumerated() {
                if case .branch(let words) = diagram.steps[rule.step].kind {
                    labels.append(tag(block.block.tag(branch: words), block.rules[i].y, rule.step))
                }
            }
        }
        tags += labels
        for rule in block.rules {
            var line = Connector(
                start: .init(point: Point(x: left, y: rule.y)), end: .init(point: Point(x: right, y: rule.y)),
                color: look.stroke, lineWidth: 1.5)
            line.dash = .dashed
            lifelines.append(
                .init(
                    key: SequencePiece.key(step: rule.step, "rule"), content: .connector(line),
                    about: "Divides the block"))
        }
        let frame = Rect(x: left, y: block.top, width: right - left, height: bottom - block.top)
        var shape = Shape(kind: .rectangle, frame: frame, fill: nil, stroke: look.stroke, lineWidth: 1.5)
        if block.block == .rect { (shape.fill, shape.stroke) = (Self.tint(block.words), nil) }
        backdrops.append(
            .init(
                key: SequencePiece.key(step: block.step, "block"), content: .shape(shape),
                about: block.block == .rect ? "Shaded steps" : "Around the steps of “\(block.block.tag(block.words))”"))
        reach(left + 10, right - 10)
        y = bottom + 10
        lastLine = nil
    }

    /// `rgb(200, 230, 255)`, `rgba(…, 0.5)` or a color of CSS. Always see-through, for a dark canvas too.
    static func tint(_ words: String) -> RGBA {
        let numbers = words.split { !$0.isNumber && $0 != "." }.compactMap { Double($0) }
        var color = RGBA(cssHex: words) ?? RGBA(r: 0.5, g: 0.6, b: 0.9)
        if words.hasPrefix("rgb"), numbers.count >= 3 {
            func share(_ i: Int) -> Double { min(1, numbers[i] / 255) }
            color = RGBA(r: share(0), g: share(1), b: share(2))
        }
        color.a = 0.35
        return color
    }
}

public extension SequenceDiagram.Block {
    /// What it is called on the board, in a word anybody knows.
    var word: String {
        switch self {
        case .loop: "Repeat"
        case .alt: "If"
        case .opt: "Maybe"
        case .par: "At the same time"
        case .critical: "Must happen"
        case .break: "Stop if"
        case .rect: "Shade"
        }
    }

    /// What its other parts are called; `nil` when it has only one part.
    var branchWord: String? {
        switch self {
        case .alt: "Otherwise"
        case .par: "And"
        case .critical: "Or"
        case .loop, .opt, .break, .rect: nil
        }
    }

    internal func tag(_ words: String) -> String { words.isEmpty ? word : "\(word): \(words)" }
    internal func tag(branch words: String) -> String {
        words.isEmpty ? branchWord ?? "" : "\(branchWord ?? ""): \(words)"
    }
}
