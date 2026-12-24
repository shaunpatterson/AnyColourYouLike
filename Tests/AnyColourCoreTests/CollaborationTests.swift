import Foundation
import Testing

@testable import AnyColourCore

struct CollaborationTests {
    @Test func concurrentEditsDeletesInsertsAndReordersConvergeInAnyOrder() throws {
        var a = Replica(sharing: sharedShapes(["one", "two", "three", "four"]))
        var b = try Replica(joining: a)
        var c = try Replica(joining: a)
        var observers = try (0..<12).map { _ in try Replica(joining: a) }
        let ids = a.editor.board.items.map(\.id)
        let changes = Self.atOnce(&a, &b, &c, ids: ids)
        var random = ShuffleGenerator(state: 1)
        for i in observers.indices {
            // Duplicated and shuffled: delivery may repeat and need not keep any order.
            for change in (changes + changes.prefix(2)).shuffled(using: &random) { try observers[i].receive(change) }
        }
        try a.receive(changes[2])
        try a.receive(changes[1])
        try b.receive(changes[0])
        try b.receive(changes[2])
        try c.receive(changes[1])
        try c.receive(changes[0])
        #expect(a.shared == b.shared)
        #expect(a.shared == c.shared)
        for observer in observers { #expect(observer.shared == a.shared) }
        let names = sharedTexts(a.shared)
        #expect(!a.shared.items.contains { $0.id == ids[1] }, "the deletion beats the concurrent edit")
        // Which of the two edits to "three" wins is arbitrary, but everyone picks the same one.
        #expect(Set(names).subtracting(["three", "three by b"]) == ["one", "four", "from a", "from c"])
        #expect(names.count == 5)
        #expect(names.first == "four")
        #expect(a.shared.title == "b's title")
        #expect(a.shared.layers.map(\.name) == ["notes"])
        #expect(a.shared.scenes.map(\.name) == ["all"])
        #expect(a.shared.paper == .lines)
        #expect(a.shared.appearance == .light)
    }

    /// Three people change the same things before any of them hears from another.
    private static func atOnce(_ a: inout Replica, _ b: inout Replica, _ c: inout Replica, ids: [UUID])
        -> [CollaborationState]
    {
        let first = a.edit { e in
            e.select(ids[1])
            e.delete()
            e.insert(sharedBox(500, "from a"))
            e.select(ids[0])
            e.bringToFront()
        }
        let second = b.edit { e in
            e.setText("two, edited after its deletion", of: ids[1])
            e.setText("three by b", of: ids[2])
            e.select(ids[3])
            e.sendToBack()
            e.rename("b's title")
        }
        let third = c.edit { e in
            e.select(ids[2])
            e.move(by: Point(x: 0, y: 70))
            e.insert(sharedBox(600, "from c"))
            e.addLayer(named: "notes")
            e.addScene(named: "all", rect: Rect(x: 0, y: 0, width: 10, height: 10))
            e.setPaper(.lines)
            e.setAppearance(.light)
        }
        return [first, second, third]
    }

    /// One participant without any connection: changes are carried over by hand.
    @Test(arguments: 0..<20 as Range<UInt64>)
    func randomSessionsConverge(seed: UInt64) throws {
        var random = ShuffleGenerator(state: seed)
        var replicas = [Replica(sharing: sharedShapes(["a", "b", "c"]))]
        replicas.append(try Replica(joining: replicas[0]))
        replicas.append(try Replica(joining: replicas[0]))
        var inboxes: [[CollaborationState]] = [[], [], []]
        for step in 0..<120 {
            let who = Int.random(in: 0..<3, using: &random)
            if Bool.random(using: &random), !inboxes[who].isEmpty {
                let next = Int.random(in: inboxes[who].indices, using: &random)
                try replicas[who].receive(inboxes[who].remove(at: next))
                continue
            }
            let change = replicas[who].edit { Self.act($0, step: step, using: &random) }
            guard !change.isEmpty else { continue }
            for other in 0..<3 where other != who { inboxes[other].append(change) }
        }
        for who in 0..<3 {
            for change in inboxes[who].shuffled(using: &random) { try replicas[who].receive(change) }
        }
        #expect(replicas[0].shared == replicas[1].shared)
        #expect(replicas[0].shared == replicas[2].shared)
    }

    private static func act(_ e: Editor, step: Int, using random: inout ShuffleGenerator) {
        let target = e.board.items.randomElement(using: &random)?.id
        if let target { e.select(target) }
        let row = Double(step % 7)
        let actions: [() -> Void] = [
            { e.insert(sharedBox(Double(step), "n\(step)")) },
            { e.delete() },
            { e.move(by: Point(x: 3, y: 4)) },
            { e.bringToFront() },
            { e.sendToBack() },
            { e.addStroke(sharedStroke(row, seed: UInt32(step))) },
            { e.erase(at: Point(x: 20, y: row), radius: 2) },
            { e.undo() },
            { e.redo() },
            { if let target { e.setText("s\(step)", of: target) } },
        ]
        actions.randomElement(using: &random)?()
    }
}
