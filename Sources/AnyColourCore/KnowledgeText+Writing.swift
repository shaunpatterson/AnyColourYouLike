import Foundation

public extension KnowledgeText {
    /// The map as text that reads as the same map.
    var written: String {
        let names = nodes.map { Self.written($0.name) }
        return (kindLines(names) + factLines(names) + loneLines(names)).joined(separator: "\n")
    }

    /// A line for each kind. What all with the same words share is only said once.
    private func kindLines(_ names: [String]) -> [String] {
        var alike: [String: [Int]] = [:]
        for i in nodes.indices { alike[nodes[i].name.sameWords, default: []].append(i) }
        return NodeKind.allCases.compactMap { kind in
            var said: [String] = []
            for i in nodes.indices where nodes[i].kind == kind {
                let others = alike[nodes[i].name.sameWords] ?? []
                if others.count > 1, others.allSatisfy({ nodes[$0].kind == kind }) {
                    if others.first == i { said.append(Self.written(Name(nodes[i].name.words))) }
                } else if kind != .item || others.count > 1 {
                    said.append(names[i])
                }
            }
            // It is what a name is when nothing is said, unless its namesakes are something else.
            let isUsual = kind == .item && said.allSatisfy { !$0.contains("#") }
            return said.isEmpty || isUsual ? nil : "\(kind.rawValue.capitalized): \(said.joined(separator: ", "))"
        }
    }

    /// Facts that begin alike share a line.
    private func factLines(_ names: [String]) -> [String] {
        var lines: [(fact: Fact, targets: [String])] = []
        for fact in facts {
            var start = fact
            start.to = 0
            let place = lines.lastIndex { line in line.fact == start }
            if let place {
                lines[place].targets.append(names[fact.to])
            } else {
                lines.append((start, [names[fact.to]]))
            }
        }
        return lines.map { "\(names[$0.fact.from]) \(Self.arrow($0.fact)) \($0.targets.joined(separator: ", "))" }
    }

    private func loneLines(_ names: [String]) -> [String] {
        let joined = Set(facts.flatMap { [$0.from, $0.to] })
        // Those of a kind have been named already, unless only their namesakes were.
        return nodes.indices.filter { i in
            !joined.contains(i)
                && (nodes[i].kind == nil || nodes[i].kind == .item
                    || nodes.count { $0.name.sameWords == nodes[i].name.sameWords } > 1)
        }
        .map { names[$0] }
    }

    // MARK: Pieces

    private static func arrow(_ fact: Fact) -> String {
        let hasHead = fact.arrow
        let (start, dash, end) =
            switch fact.kind {
            case .solid: hasHead ? ("-", "-", "->") : ("---", "---", "---")
            case .dashed: hasHead ? ("..", "..", "..>") : ("--", "--", "--")
            case .strong: hasHead ? ("=", "=", "=>") : ("==", "==", "==")
            case .accent: hasHead ? ("~", "~", "~>") : ("~~", "~~", "~~")
            }
        let back = fact.backArrow ? "<" : ""
        guard !fact.label.isEmpty else { return back + (hasHead ? end : dash) }
        let plain = back + start + (hasHead ? fact.label : " \(fact.label) ") + end
        let read = KnowledgeText("a \(plain) b").facts
        var wanted = fact
        (wanted.from, wanted.to) = (0, 1)
        return read == [wanted] ? plain : back + start + quoted(fact.label) + end
    }

    /// In quotes if it would otherwise read as something else.
    private static func written(_ name: Name) -> String {
        let tag = name.tag.map { "#\($0)" } ?? ""
        let read = KnowledgeText(name.words)
        let hasMarks = (try? LineScanner.pieces(of: name.words[...]).contains(where: \.isMark)) ?? true
        let isPlain =
            !hasMarks && !name.words.contains { "|:;\"“”\t".contains($0) }
            && read.nodes.map(\.name) == [Name(name.words)] && read.problems.isEmpty
        return (isPlain ? name.words : quoted(name.words)) + tag
    }

    private static func quoted(_ words: String) -> String {
        let line = words.map { $0.isNewline ? " " : String($0) }.joined()
        return "\"\(line.replacing("\"", with: "\"\""))\""
    }
}
