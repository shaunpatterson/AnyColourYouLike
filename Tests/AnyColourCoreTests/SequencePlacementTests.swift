import Foundation
import Testing

@testable import AnyColourCore

/// Where the parts of a sequence diagram are, as somebody looks at them.
struct SequencePlacementTests {
    private struct Picture {
        let parts: [String: Item.Content]

        init(_ lines: String, _ theme: SequenceTheme = .spectrum) {
            let diagram = SequenceDiagram.reading("sequenceDiagram\n" + lines).diagram
            parts = Dictionary(uniqueKeysWithValues: SequenceMaker.pieces(diagram, theme).map { ($0.key, $0.content) })
        }

        func shape(_ key: String) throws -> Shape {
            guard case .shape(let shape) = parts[key] else { throw CocoaError(.featureUnsupported) }
            return shape
        }
        func box(_ key: String) throws -> Rect { try shape(key).frame }
        func line(_ key: String) throws -> Connector {
            guard case .connector(let line) = parts[key] else { throw CocoaError(.featureUnsupported) }
            return line
        }
        static let usualLoop = SequenceSize.loop
        /// The middle of somebody.
        func x(_ person: String) throws -> Double { try line("@\(person).life").start.point.x }
        func y(_ step: Int) throws -> Double { try line("\(step).line").end.point.y }
    }

    // MARK: People

    @Test func namesFitInTheirBoxesWhichStandApart() throws {
        let made = Picture(
            "participant A as Somebody with a very long name indeed\nparticipant B\nparticipant C as Notes\nA->>B: x"
        )
        let boxes = try ["A", "B", "C"].map { try made.box("@\($0).box") }
        #expect((166...190).contains(boxes[0].width) && (90...120).contains(boxes[1].width))
        #expect((66...110).contains(boxes[0].height), "three lines")
        #expect(boxes.allSatisfy { $0.y == boxes[0].y && $0.height == boxes[0].height })
        for (a, b) in zip(boxes, boxes.dropFirst()) { #expect((25...40).contains(b.minX - a.maxX)) }
        for (name, box) in zip(["A", "B", "C"], boxes) {
            let life = try made.line("@\(name).life")
            #expect(life.start.point == Point(x: box.midX, y: box.maxY) && life.dash == .dashed)
            #expect(try life.end.point.y > made.y(0) + 10)
        }
        #expect(try made.y(0) > boxes[0].maxY + 10)
    }

    @Test func aPersonHasAFigureAboveTheBox() throws {
        let made = Picture("actor A\nparticipant B\nA->>B: x")
        let (figure, box) = try (made.box("@A.figure"), made.box("@A.box"))
        #expect(figure.midX == box.midX && figure.maxY < box.minY && figure.maxY > box.minY - 20)
        #expect(made.parts["@B.figure"] == nil)
        #expect(try made.box("@B.box").y == box.y && made.box(SequencePiece.frameKey).minY < figure.minY - 20)
        let without = Picture("participant A\nparticipant B\nA->>B: x")
        #expect(try without.box("@A.box").y < box.y - 30, "no room is left for figures that are not there")
    }

    // MARK: Words

    @Test(arguments: ["A->>B", "B->>A", "B->>C"])
    func aShortMessageIsOnOneLineAndALongOneIsBroken(sides: String) throws {
        let short = "Ask for the list of things"
        let made = Picture("participant A\nparticipant B\nparticipant C\n\(sides): \(short)")
        let needed = SequenceRuler.natural(short, SequenceSize.words)
        #expect(needed > 6 * Double(short.count))
        #expect((needed...(needed + 40)).contains(try made.line("0.line").besideWidth))
        let busy = Picture("activate A\nactivate B\nactivate C\n\(sides): \(short)")
        #expect(try busy.line("3.line").besideWidth >= needed, "also between bars")
        let long = Picture(
            "participant A\nparticipant B\nparticipant C\n\(sides): " + String(repeating: "many words ", count: 20))
        #expect((190...240).contains(try long.line("0.line").besideWidth))
    }

    @Test func wordsAreClearOfTheLineAbove() throws {
        let made = Picture("A->>B: one\nB->>A: two")
        let top = try made.line("1.line").besideBox(width: 20, height: 18).minY
        #expect((18...30).contains(try top - made.y(0)))
    }

    @Test func whatIsWrittenInABoxFitsInIt() throws {
        for count in 1...24 {
            let words = Array(repeating: "word", count: count).joined(separator: " ")
            let made = Picture("participant A as \(words)\nalt \(words)\nA->>A:\nNote over A: \(words)\nend")
            for key in ["@A.box", "0.tag", "2.note"] {
                let shape = try made.shape(key)
                let room = shape.frame.width - 2 * SequenceSize.inset
                let lines = SequenceRuler.wrapped(shape.text, shape.textStyle, in: room + 0.01).count
                let height = Double(lines) * shape.textStyle.size * 1.25
                #expect(shape.frame.height >= height + 8, "\(key) with \(count)")
                #expect(shape.frame.height < height + 50 && shape.frame.width < 290, "\(key) with \(count)")
                #expect(lines > 1 || room >= SequenceRuler.natural(shape.text, shape.textStyle))
            }
        }
    }

    @Test func whatSomebodySaysToThemselvesIsClearOfTheNext() throws {
        let words = "Look it up in the book"
        let made = Picture("participant A\nparticipant B\nA->>A: \(words)\nA->>B: x")
        let line = try made.line("0.line")
        let out = try made.x("A") + (line.loop ?? 0)
        #expect((20...60).contains(line.loop ?? 0) && line.end.point.y > line.start.point.y + 15)
        let left = try made.x("B") - out - SequenceRuler.natural(words, SequenceSize.words)
        #expect((16...60).contains(left))
        // However many lines they need, what comes next is under them.
        let long = Picture("A->>A: \(String(repeating: "many words ", count: 12))\nA->>B:")
        #expect(try long.y(1) > long.line("0.line").start.point.y + 5 * 17)
    }

    @Test func notesAreBesideOrOverThoseTheyAreAbout() throws {
        let words = "With more words than go on a line"
        let made = Picture(
            """
            participant A
            participant B
            participant C
            participant D
            Note left of B: \(words)
            Note right of B: \(words)
            Note over B: \(words)
            Note over B,C: \(words)
            Note over A: 1<br/>2<br/>3<br/>4<br/>5
            Note over A: 1
            """)
        let x = try ["A", "B", "C", "D"].map(made.x)
        let notes = try (0..<6).map { try made.box("\($0).note") }
        #expect(notes[0].minX > x[0] + 8 && notes[0].maxX < x[1] - 8)
        #expect(notes[1].minX > x[1] + 8 && notes[1].maxX < x[2] - 8)
        #expect(notes[2].midX == x[1] && notes[2].minX > x[0] + 8 && notes[2].maxX < x[2] - 8)
        #expect(notes[3].minX < x[1] - 20 && notes[3].maxX > x[2] + 20 && notes[3].maxX < x[3] - 8)
        #expect(notes[2].width > 130 && notes[2].height > notes[5].height + 10)
        #expect((85...115).contains(notes[4].height) && (30...45).contains(notes[5].height))
        for (above, below) in zip(notes, notes.dropFirst()) { #expect((8...30).contains(below.minY - above.maxY)) }
    }

    @Test func messagesHaveNumbersHeadsAndEvenSteps() throws {
        let made = Picture("autonumber 10 5\nA->>B: one\nB-->A:\nA<<->>B: two\nA-xB:\nB-)A: three")
        let labels = try (0..<5).map { try made.line("\($0).line").label }
        #expect(labels == ["10. one", "15.", "20. two", "25.", "30. three"])
        #expect(try (0..<3).map { try made.line("\($0).line").start.arrow } == [false, false, true])
        #expect(try (0..<3).map { try made.line("\($0).line").end.arrow } == [true, false, true])
        let lines = try (0..<5).map { try made.line("\($0).line") }
        #expect(lines.map(\.tip) == [nil, nil, nil, .cross, .open] && lines.allSatisfy { $0.labelBeside == true })
        let silent = Picture("A->>B:\nB->>A:\nA->>B:")
        let steps = try [silent.y(1) - silent.y(0), silent.y(2) - silent.y(1)]
        #expect(steps[0] == steps[1] && (15...35).contains(steps[0]), "close together without words")
    }

    // MARK: Bars

    @Test func aBarGoesFromTheMessageThatBeginsItToTheOneThatEndsIt() throws {
        let made = Picture("A->>B: go\nactivate B\nA->>B: more\nB->>A: done\ndeactivate B\nA->>B: bye")
        let bar = try made.box("1.bar")
        #expect(try bar.minY == made.y(0) && bar.maxY == made.y(3) && bar.midX == made.x("B"))
        #expect(try made.line("0.line").end.point.x == bar.minX && made.line("3.line").start.point.x == bar.minX)
        #expect(try made.line("5.line").end.point.x == made.x("B"))
    }

    @Test func aBarOnABarIsSetAsideAndEndsFirst() throws {
        let made = Picture("A->>+B: 1\nB->>+B: 2\nB->>-B: 3\nB->>-A: 4")
        let (outer, inner) = try (made.box("0.bar"), made.box("1.bar"))
        #expect(inner.midX > outer.midX + 2 && inner.minX < outer.maxX)
        let (begins, ends) = try (made.line("1.line"), made.line("2.line"))
        #expect(begins.start.point.x == outer.maxX && begins.end.point.x == inner.maxX)
        #expect(ends.start.point.x == inner.maxX && ends.loop == Picture.usualLoop)
        #expect(begins.start.point.x + (begins.loop ?? 0) == inner.maxX + Picture.usualLoop, "it goes out as far")
        #expect(outer.minY < inner.minY && inner.maxY < outer.maxY)
    }

    @Test func aBarWithoutMessagesCanBeSeenAndAnOpenOneGoesToTheEnd() throws {
        let made = Picture("A->>B: x\nNote over A: 1\nactivate A\ndeactivate A\nNote over A: 2\nactivate B")
        let bar = try made.box("2.bar")
        #expect(try bar.height >= 12 && bar.minY >= made.box("1.note").maxY && bar.maxY < made.box("4.note").minY)
        let open = try made.box("5.bar")
        #expect(try open.minY >= made.box("4.note").maxY && open.maxY > open.minY + 10)
        #expect(try open.maxY < made.line("@B.life").end.point.y)
    }
}
