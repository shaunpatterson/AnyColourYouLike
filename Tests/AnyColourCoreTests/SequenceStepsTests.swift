import Foundation
import Testing

@testable import AnyColourCore

/// Steps and people of a diagram at the edges of what can be done with them.
struct SequenceStepsTests {
    private func say(_ words: String) -> SequenceDiagram.Step {
        .init(.message(.init(from: "A", to: "B", words: words)))
    }

    private func diagram(_ words: [String]) -> SequenceDiagram {
        SequenceDiagram(participants: [.init(id: "A", name: "A"), .init(id: "B", name: "B")], steps: words.map(say))
    }

    private func words(_ diagram: SequenceDiagram) -> [String] {
        diagram.steps.map { if case .message(let message) = $0.kind { message.words } else { "?" } }
    }

    @Test func aStepIsOnlyMovedToAnotherPlace() {
        var made = diagram(["1", "2", "3"])
        let two = made.steps[1].id
        let same = [made.move(two, to: 1), made.move(two, to: 2)]
        #expect(same == [false, false] && words(made) == ["1", "2", "3"])
        let moved = [made.move(two, to: 0), made.move(two, to: 3)]
        #expect(moved == [true, true] && words(made) == ["1", "3", "2"])
        let past = [made.move(two, earlier: false), made.move(made.steps[0].id, earlier: true)]
        #expect(past == [false, false] && words(made) == ["1", "3", "2"])
    }

    @Test func aStepKnowsTheBlockAroundIt() throws {
        let text = "sequenceDiagram\nloop\nalt\nA->>B: 1\nend\nopt\nend\nA->>B: 2\nend\nA->>B: 3"
        let made = try #require(SequenceDiagram(text))
        #expect([2, 6, 8].map(made.opener) == [1, 0, nil])
    }

    @Test func thereIsRoomForAsManyAsAreAllowed() {
        var made = diagram(Array(repeating: "x", count: SequenceDiagram.stepLimit - 2))
        #expect(made.wrap(made.steps[0].id, in: .loop) != nil && made.steps.count == SequenceDiagram.stepLimit)
        made.insert([say("y")], at: 0)
        #expect(made.steps.count == SequenceDiagram.stepLimit)
        made.steps.removeLast()
        #expect(made.wrap(made.steps[1].id, in: .loop) == nil)
        made.insert([say("y")], at: 0)
        #expect(words(made).first == "y" && made.steps.count == SequenceDiagram.stepLimit)
        made.addParticipants((0..<99).map { "Kim \($0)" }.joined(separator: ","))
        #expect(made.participants.count == SequenceDiagram.participantLimit)
    }

    @Test func stepsThatSayTheSameAreNeverTakenForEachOtherTwice() {
        for seed in 1...300 {
            var dice = Dice(seed)
            func some() -> SequenceDiagram {
                diagram((0..<Int.random(in: 0...6, using: &dice)).map { _ in "\(Int.random(in: 1...3, using: &dice))" })
            }
            let old = some()
            var new = some()
            new.adoptSteps(of: old)
            let ids = Set(new.steps.map(\.id))
            #expect(ids.count == new.steps.count, "seed \(seed)")
            #expect(ids.intersection(old.steps.map(\.id)).count == min(ids.count, old.steps.count), "seed \(seed)")
            let stayed = new.steps.count { step in old.place(of: step.id).map { old.steps[$0] == step } == true }
            let alike = ["1", "2", "3"].map { said in
                min(words(old).count { $0 == said }, words(new).count { $0 == said })
            }
            #expect(stayed == alike.reduce(0, +), "what is still said stays the same step, seed \(seed)")
        }
    }

    @Test func aNoteInThePlaceOfAMessageIsAnother() {
        let old = diagram(["1", "2"])
        var new = diagram(["1", "2"])
        new.steps[1] = .init(.note(.init(.over, of: ["A"], words: "2")))
        new.adoptSteps(of: old)
        #expect(new.steps.map { old.place(of: $0.id) } == [0, nil])
    }
}
