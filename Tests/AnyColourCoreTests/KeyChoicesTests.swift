import Foundation
import Testing

@testable import AnyColourCore

/// Choosing keys for commands, and keeping the choices.
@Suite struct KeyChoicesTests {
    private static let duplicate = KeyedCommand(name: "Duplicate", standard: Keystroke(.character("d"), command: true))
    private static let group = KeyedCommand(name: "Group", standard: Keystroke(.character("g"), command: true))
    private static let turn = KeyedCommand(name: "Turn Page", standard: nil)
    private static let copy = KeyedCommand(
        name: "Copy", standard: Keystroke(.character("c"), command: true), isFixed: true)
    private static let zoom = KeyedCommand(name: "Zoom In", standard: Keystroke(.character("+"), command: true))
    private static let all = [duplicate, group, turn, copy, zoom]
    private static let free = Keystroke(.character("j"), command: true)

    private var choices = KeyChoices()

    private mutating func give(_ keys: Keystroke..., to command: KeyedCommand) -> KeyRefusal? {
        choices.give(keys, to: command, among: Self.all)
    }

    @Test mutating func aKeyIsGivenTakenAwayAndPutBack() {
        #expect(give(Self.free, to: Self.duplicate) == nil)
        #expect(choices.key(of: Self.duplicate) == Self.free)
        choices.remove(Self.duplicate)
        #expect(choices.key(of: Self.duplicate) == nil)
        #expect(choices.restore(Self.duplicate, among: Self.all) == nil)
        #expect(choices.key(of: Self.duplicate) == Self.duplicate.standard)
        #expect(choices == KeyChoices())
    }

    @Test mutating func aClashIsRefusedByNameAndChangesNothing() throws {
        let taken = try #require(Self.group.standard)
        #expect(give(taken, to: Self.duplicate) == .taken(taken, by: "Group"))
        #expect(choices == KeyChoices())
        // Once it is free it can be had, and the first owner cannot have it back by default.
        choices.remove(Self.group)
        #expect(give(taken, to: Self.duplicate) == nil)
        let before = choices
        #expect(choices.restore(Self.group, among: Self.all) == .taken(taken, by: "Duplicate"))
        #expect(choices == before)
        choices.restoreAll()
        #expect(choices.key(of: Self.group) == taken && choices.key(of: Self.duplicate) == Self.duplicate.standard)
    }

    @Test mutating func aSignMadeWithShiftClashesWithTheKeyItIs() {
        let pressed = Keystroke(.character("="), command: true, shift: true)
        let sign = Keystroke(.character("+"), command: true)
        #expect(give(pressed, sign, to: Self.turn) == .taken(pressed, by: "Zoom In"))
        #expect(give(pressed, sign, to: Self.zoom) == nil)
        #expect(choices == KeyChoices(), "it is the key it has anyway")
    }

    @Test mutating func aCommandThatIsAwayKeepsItsKey() {
        #expect(give(Self.free, to: KeyedCommand(name: "Stop Sharing or Leave", standard: nil)) == nil)
        #expect(give(Self.free, to: Self.turn) == .taken(Self.free, by: "Stop Sharing or Leave"))
        // A newer version may bring a command with a key somebody uses already.
        let new = KeyedCommand(name: "New", standard: Self.free)
        #expect(choices.key(of: new) == nil)
    }

    @Test(arguments: [
        Keystroke(.character("q"), command: true), Keystroke(.character("h"), command: true),
        Keystroke(.character("m"), command: true), Keystroke(.character("w"), command: true),
        Keystroke(.character(","), command: true), Keystroke(.character("x"), command: true),
        Keystroke(.character("c"), command: true), Keystroke(.character("v"), command: true),
        Keystroke(.special(.tab), command: true), Keystroke(.special(.space), command: true),
        Keystroke(.special(.up)), Keystroke(.special(.left), shift: true), Keystroke(.special(.enter)),
        Keystroke(.special(.delete)), Keystroke(.special(.escape)),
    ])
    func whatTheSystemOrTheCanvasNeedsIsRefused(key: Keystroke) {
        var mine = KeyChoices()
        #expect(mine.give([key], to: Self.turn, among: []) == .reserved(key))
        #expect(mine == KeyChoices())
    }

    /// Quitting, screenshots, hiding the others, full screen and so on. What needs another key held down with it is
    /// free with those that do nothing.
    @Test func whatTheSystemDoesWithTwoKeysHeldDownIsRefusedAndTheRestIsFree() {
        let withShift = "q345/`".map { Keystroke(.character($0), command: true, shift: true) }
        let withOption = "hmwd".map { Keystroke(.character($0), command: true, option: true) }
        let withControl = "fsq".map { Keystroke(.character($0), command: true, control: true) }
        for key in withShift + withOption + withControl {
            var mine = KeyChoices()
            #expect(mine.give([key], to: Self.turn, among: []) == .reserved(key))
        }
        for key in [
            Keystroke(.character("h"), command: true, shift: true),
            Keystroke(.character("q"), command: true, option: true),
            Keystroke(.character("d"), command: true, control: true),
            Keystroke(.character("q"), shift: true, control: true),
        ] {
            var mine = KeyChoices()
            #expect(mine.give([key], to: Self.turn, among: []) == nil)
            #expect(mine.key(of: Self.turn) == key)
        }
    }

    @Test func theChoicesAreReadBackAsTheyWere() throws {
        var mine = KeyChoices()
        #expect(mine.give([Self.free], to: Self.duplicate, among: Self.all) == nil)
        let arrow = Keystroke(.special(.up), shift: true, option: true, control: true)
        #expect(mine.give([arrow], to: Self.turn, among: Self.all) == nil)
        mine.remove(Self.group)
        let data = try JSONEncoder().encode(mine)
        #expect(try JSONDecoder().decode(KeyChoices.self, from: data) == mine)
    }

    @Test func damagedChoicesFallBackToTheDefaults() throws {
        let json = """
            {
                "Duplicate": {"key": "banana", "command": true}, "Zoom In": 7,
                "Copy": {"key": "q", "command": true}, "Group": {"key": "j", "command": "yes"},
                "A": {"key": "y", "command": true}, "Turn Page": {"key": "y", "command": true}, "B": {"key": ""},
                "C": {"key": "\\u0007"}, "D": null
            }
            """
        let read = try JSONDecoder().decode(KeyChoices.self, from: Data(json.utf8))
        #expect(read.all == ["A": .key(Keystroke(.character("y"), command: true)), "D": .noKey])
        for command in Self.all { #expect(read.key(of: command) == command.standard) }
    }
}
