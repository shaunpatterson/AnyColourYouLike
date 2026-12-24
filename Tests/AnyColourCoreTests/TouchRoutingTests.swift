import Foundation
import Testing

@testable import AnyColourCore

struct TouchRoutingTests {
    private func routing(
        _ tool: Tool, pencilDraws: Bool = true, fingerDraws: Bool = true, oneFingerScrolls: Bool = true,
        editingText: Bool = false
    ) -> TouchRouting {
        TouchRouting(
            tool: tool, pencilDraws: pencilDraws, fingerDraws: fingerDraws, oneFingerScrolls: oneFingerScrolls,
            editingText: editingText)
    }

    @Test(arguments: [Tool.select, .hand, .pen])
    func thePencilDrawsWithoutChoosingDrawFirst(tool: Tool) {
        #expect(routing(tool).role(pencil: true, onHandle: false) == .ink)
    }

    @Test(arguments: [
        Tool.eraser, .lasso, .laser, .room, .shape(.star), .sticky, .text, .connector(arrow: true),
    ])
    func thePencilUsesAToolThatWasPicked(tool: Tool) {
        #expect(routing(tool).role(pencil: true, onHandle: false) == .tool)
    }

    @Test func thePencilDragsHandlesAndEndsTyping() {
        #expect(routing(.select).role(pencil: true, onHandle: true) == .tool)
        #expect(routing(.select, editingText: true).role(pencil: true, onHandle: false) == .tool)
    }

    @Test func turnedOffThePencilActsLikeAFinger() {
        #expect(routing(.select, pencilDraws: false).role(pencil: true, onHandle: false) == .tool)
        #expect(routing(.pen, pencilDraws: false).role(pencil: true, onHandle: false) == .ink)
    }

    @Test func fingersKeepSelectingAndScrolling() {
        #expect(routing(.select).role(pencil: false, onHandle: false) == .tool)
        #expect(routing(.hand).role(pencil: false, onHandle: false) == .tool)
        #expect(routing(.pen).role(pencil: false, onHandle: false) == .ink)
        #expect(routing(.pen, fingerDraws: false).role(pencil: false, onHandle: false) == .pan)
    }

    @Test func pencilGesturesSwitchBackAndForth() {
        #expect(PencilGesture.switchEraser.tool(from: .select, previous: nil) == .eraser)
        #expect(PencilGesture.switchEraser.tool(from: .eraser, previous: .select) == .select)
        #expect(PencilGesture.switchPrevious.tool(from: .pen, previous: .lasso) == .lasso)
        #expect(PencilGesture.showPalette.tool(from: .select, previous: nil) == .pen)
        #expect(PencilGesture.showPalette.tool(from: .pen, previous: .eraser) == nil)
        #expect(PencilGesture.ignore.tool(from: .select, previous: .pen) == nil)
    }
}
