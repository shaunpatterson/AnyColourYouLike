import AnyColourCore
import SwiftUI

/// A tool as people see it.
struct ToolChoice: Equatable, Identifiable {
    let title: String
    let icon: String
    let tool: Tool
    let key: KeyEquivalent

    var id: String { title }
    var commandKey: CommandKey { CommandKey(title, KeyboardShortcut(key, modifiers: [])) }

    static let select = Self(title: "Select", icon: "cursorarrow", tool: .select, key: "v")
    static let lasso = Self(title: "Lasso", icon: "lasso", tool: .lasso, key: "q")
    static let pan = Self(title: "Pan", icon: "hand.raised", tool: .hand, key: "h")
    static let draw = Self(title: "Draw", icon: "pencil.tip", tool: .pen, key: "p")
    static let erase = Self(title: "Erase", icon: "eraser", tool: .eraser, key: "e")
    static let rectangle = Self(title: "Rectangle", icon: "rectangle", tool: .shape(.rectangle), key: "r")
    static let ellipse = Self(title: "Ellipse", icon: "circle", tool: .shape(.ellipse), key: "o")
    static let sticky = Self(title: "Sticky Note", icon: "note.text", tool: .sticky, key: "s")
    static let text = Self(title: "Text", icon: "textformat", tool: .text, key: "t")
    static let line = Self(title: "Line", icon: "line.diagonal", tool: .connector(arrow: false), key: "l")
    static let arrow = Self(title: "Arrow", icon: "arrow.up.right", tool: .connector(arrow: true), key: "a")
    static let frame = Self(title: "Frame", icon: "rectangle.dashed", tool: .frame, key: "f")
    static let room = Self(
        title: "Make Room", icon: "arrow.up.and.line.horizontal.and.arrow.down", tool: .room, key: "m")
    static let laser = Self(title: "Laser Pointer", icon: "rays", tool: .laser, key: "z")

    static let all = [
        select, lasso, pan, draw, erase, rectangle, ellipse, sticky, text, line, arrow, frame, room, laser,
    ]
}

/// The tool strip at each width. What has no button of its own is in a menu, so nothing is ever out of reach.
enum ToolStripLayout: CaseIterable {
    enum Entry: Equatable {
        case tool(ToolChoice)
        case shapes, lines, insert, stickers, more
        case divider
    }

    /// Widest first: a landscape iPad, a portrait iPad, half a screen, and the narrowest window.
    case full, regular, narrow, tight
    /// What everyone needs, for somebody new.
    case simple

    var entries: [Entry] {
        switch self {
        case .full:
            [
                .tool(.select), .tool(.lasso), .tool(.pan), .tool(.draw), .tool(.erase), .divider, .shapes,
                .tool(.rectangle), .tool(.ellipse), .tool(.sticky), .tool(.text), .tool(.line), .tool(.arrow),
                .tool(.frame), .tool(.room), .insert, .stickers, .divider, .tool(.laser),
            ]
        case .regular:
            [
                .tool(.select), .tool(.lasso), .tool(.pan), .tool(.draw), .tool(.erase), .divider, .shapes,
                .tool(.sticky), .tool(.text), .lines, .tool(.frame), .tool(.room), .insert, .stickers,
                .tool(.laser),
            ]
        case .narrow: [.tool(.select), .tool(.draw), .tool(.erase), .shapes, .tool(.sticky), .insert, .more]
        case .simple:
            [
                .tool(.select), .tool(.draw), .tool(.erase), .tool(.sticky), .tool(.text), .insert, .divider, .more,
            ]
        case .tight: [.tool(.select), .tool(.draw), .tool(.erase), .insert, .more]
        }
    }

    /// Tools found only in the More menu.
    var folded: [ToolChoice] {
        let shown = entries.flatMap { entry -> [ToolChoice] in
            switch entry {
            case .tool(let choice): [choice]
            case .shapes: [.rectangle, .ellipse]
            case .lines: [.line, .arrow]
            case .insert, .stickers, .more, .divider: []
            }
        }
        return ToolChoice.all.filter { !shown.contains($0) }
    }
}
