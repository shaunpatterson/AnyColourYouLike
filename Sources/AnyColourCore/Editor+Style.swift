import Foundation

/// The look of an item, independent of its kind.
private struct ItemStyle {
    var fill: RGBA?
    var line: RGBA?
    var text: TextStyle?
}

extension Editor {
    // MARK: Style

    public func copyStyle() { styleClipboard = selectedItems.first?.content }

    public func pasteStyle() {
        guard let source = styleClipboard else { return }
        let style = Self.style(of: source)
        updateSelected { item in Self.apply(style, to: &item.content) }
    }

    public func setColor(_ color: RGBA) {
        updateSelected { item in
            switch item.content {
            case .ink(var strokes):
                for i in strokes.indices { strokes[i].color = color }
                item.content = .ink(strokes)
            case .connector: Self.apply(ItemStyle(line: color), to: &item.content)
            case .text(var v):
                v.style.color = color
                item.content = .text(v)
            default: Self.apply(ItemStyle(fill: color), to: &item.content)
            }
        }
    }

    public func setStrokeColor(_ color: RGBA?) {
        updateSelected { item in
            guard case .shape(var v) = item.content else { return }
            v.stroke = color
            item.content = .shape(v)
        }
    }

    public func setTextStyle(_ body: (inout TextStyle) -> Void) {
        updateSelected { item in
            switch item.content {
            case .shape(var v):
                body(&v.textStyle)
                item.content = .shape(v)
            case .sticky(var v):
                body(&v.textStyle)
                item.content = .sticky(v)
            case .text(var v):
                body(&v.style)
                item.content = .text(v)
            case .table(var v):
                v.restyleAllText(body)
                item.content = .table(v)
            case .ink, .picture, .connector, .link, .file, .board: break
            }
        }
    }

    /// New `content` with the look of `source`, the item it goes with.
    static func matching(_ content: Item.Content, to source: Item.Content) -> Item.Content {
        var next = content
        if case .shape(var shape) = content, case .shape(let model) = source {
            (shape.fill, shape.stroke, shape.lineWidth) = (model.fill, model.stroke, model.lineWidth)
            (shape.dash, shape.shadow, shape.textStyle) = (model.dash, model.shadow, model.textStyle)
            return .shape(shape)
        }
        var style = style(of: source)
        // Words picked to show up on a filled item may not show up on the canvas.
        if case .text(let box) = content, style.fill != nil { style.text?.color = box.style.color }
        apply(style, to: &next)
        return next
    }

    private static func style(of content: Item.Content) -> ItemStyle {
        switch content {
        case .shape(let v): ItemStyle(fill: v.fill, line: v.stroke, text: v.textStyle)
        case .sticky(let v): ItemStyle(fill: v.color, text: v.textStyle)
        case .text(let v): ItemStyle(text: v.style)
        case .table(let v): ItemStyle(line: v.lineColor, text: v.textStyle)
        case .connector(let v): ItemStyle(line: v.color)
        case .ink(let v): ItemStyle(line: v.first?.color)
        case .picture, .link, .file, .board: ItemStyle()
        }
    }

    private static func apply(_ style: ItemStyle, to content: inout Item.Content) {
        let (fill, line, text) = (style.fill, style.line, style.text)
        switch content {
        case .shape(var v):
            v.fill = fill ?? v.fill
            v.stroke = line ?? v.stroke
            v.textStyle = text ?? v.textStyle
            content = .shape(v)
        case .sticky(var v):
            v.color = fill ?? v.color
            v.textStyle = text ?? v.textStyle
            content = .sticky(v)
        case .text(var v):
            v.style = text ?? v.style
            content = .text(v)
        case .table(var v):
            v.lineColor = line ?? fill ?? v.lineColor
            v.textStyle = text ?? v.textStyle
            content = .table(v)
        case .connector(var v):
            v.color = line ?? v.color
            content = .connector(v)
        case .ink, .picture, .link, .file, .board: break
        }
    }
}
