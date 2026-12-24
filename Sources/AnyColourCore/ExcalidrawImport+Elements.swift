import Foundation

/// Turns decoded elements into items. Identities are chosen up front so arrows can refer to later shapes.
struct ExcalidrawImporter {
    /// Excalidraw draws freehand strokes this much wider than `strokeWidth`.
    private static let freedrawScale = 4.25
    /// Matches the inset the board draws text with.
    private static let textInset = 8.0

    private var elements: [ExcalidrawElement] = []
    private var byID: [String: ExcalidrawElement] = [:]
    private var ids: [String: UUID] = [:]
    /// Text drawn inside a shape or on an arrow, by the container's element id.
    private var labels: [String: ExcalidrawElement] = [:]
    private var groups: [String: UUID] = [:]

    init(_ decoded: [ExcalidrawElement]) {
        for element in decoded where element.isDeleted != true && element.hasUsableGeometry {
            guard byID[element.id] == nil else { continue }
            byID[element.id] = element
            ids[element.id] = UUID()
            elements.append(element)
        }
        for element in elements where element.type == "text" {
            if let container = element.containerId, byID[container]?.canHoldText == true {
                labels[container] = element
            }
        }
        for name in elements.compactMap({ $0.groupIds?.last }) where groups[name] == nil {
            groups[name] = UUID()
        }
    }

    func items() -> [Item] {
        // Excalidraw draws a frame over what is in it, and here it goes behind.
        elements.filter(\.isFrame).compactMap(item) + elements.filter { !$0.isFrame }.compactMap(item)
    }

    private func item(for element: ExcalidrawElement) -> Item? {
        guard let id = ids[element.id], let content = content(for: element) else { return nil }
        // Lines and ink carry their rotation in their points.
        let turns =
            switch content {
            case .connector, .ink: false
            default: true
            }
        var meta = ItemMeta(link: element.link.flatMap(ImportLimit.webLink))
        if let frame = element.frameId, byID[frame]?.isFrame == true, !element.isFrame { meta.container = ids[frame] }
        if let opacity = element.opacity, opacity.isFinite, opacity < 100 { meta.opacity = max(0, opacity) / 100 }
        return Item(
            id: id, content: content, locked: element.locked ?? false,
            group: element.groupIds?.last.flatMap { groups[$0] }, rotation: turns ? element.angle ?? 0 : 0,
            meta: meta)
    }

    private func content(for element: ExcalidrawElement) -> Item.Content? {
        switch element.type {
        case "rectangle": shape(element.roundness == nil ? .rectangle : .roundedRectangle, element)
        case "ellipse": shape(.ellipse, element)
        case "diamond": shape(.diamond, element)
        case "stickynote": sticky(element)
        case "text": textBox(element)
        case "arrow", "line": linear(element)
        case "freedraw": ink(element)
        case "image": picture(element)
        case "frame", "magicframe":
            frame(element).map { .shape(Editor.frame($0, titled: ImportLimit.text(element.name ?? "Frame"))) }
        default: nil
        }
    }

    // MARK: Boxes

    func frame(_ element: ExcalidrawElement) -> Rect? {
        let a = Point(x: element.x, y: element.y)
        let rect = Rect(a, a + Point(x: element.width ?? 0, y: element.height ?? 0))
        return rect.width > 0 && rect.height > 0 ? rect : nil
    }

    private func shape(_ kind: Shape.Kind, _ element: ExcalidrawElement) -> Item.Content? {
        frame(element).map { .shape(styled(kind, $0, element)) }
    }

    private func styled(_ kind: Shape.Kind, _ frame: Rect, _ element: ExcalidrawElement) -> Shape {
        var shape = Shape(
            kind: kind, frame: frame, fill: paint(element.backgroundColor, or: nil),
            stroke: paint(element.strokeColor, or: .black), lineWidth: lineWidth(element))
        shape.dash = dash(element)
        if let label = labels[element.id] {
            shape.text = label.words
            shape.textStyle = style(label)
        }
        return shape
    }

    private func sticky(_ element: ExcalidrawElement) -> Item.Content? {
        guard let frame = frame(element) else { return nil }
        let label = labels[element.id]
        return .sticky(
            Sticky(
                frame: frame, text: label?.words ?? "",
                color: paint(element.backgroundColor, or: .yellow) ?? .yellow,
                textStyle: label.map(style) ?? TextStyle()))
    }

    private func textBox(_ element: ExcalidrawElement) -> Item.Content? {
        let isLabel = element.containerId.flatMap { labels[$0] }?.id == element.id
        guard !isLabel, !element.words.isEmpty, let tight = frame(element) else { return nil }
        // Our fonts differ a little from Excalidraw's and text is inset, so give the box some room.
        let slack = Self.textInset + tight.width * 0.05
        let room = Rect(
            x: tight.x - slack, y: tight.y - Self.textInset, width: tight.width + 2 * slack,
            height: tight.height + 2 * Self.textInset)
        return .text(TextBox(frame: room, text: element.words, style: style(element)))
    }

    // MARK: Lines and ink

    private func relativePoints(_ element: ExcalidrawElement) -> [Point] {
        (element.points ?? []).map { Point(x: element.x + $0[0], y: element.y + $0[1]) }
    }

    private func box(_ points: [Point]) -> Rect {
        points.dropFirst().reduce(Rect(points[0], points[0])) { $0.union(Rect($1, $1)) }
    }

    private func linear(_ element: ExcalidrawElement) -> Item.Content? {
        let upright = relativePoints(element)
        guard upright.count >= 2 else { return nil }
        // A connector only has two ends; a longer plain line keeps its outline as a shape.
        if element.type == "line", upright.count > 2 { return outline(upright, element) }
        let centre = box(upright).center
        let angle = element.angle ?? 0
        let start = upright[0].rotated(by: angle, around: centre)
        let end = upright[upright.count - 1].rotated(by: angle, around: centre)
        let route: Connector.Route =
            if element.elbowed == true {
                .elbow
            } else {
                upright.count > 2 && element.roundness != nil ? .curved : .straight
            }
        var connector = Connector(
            start: .init(item: target(element.startBinding), point: start, arrow: element.startArrowhead != nil),
            end: .init(item: target(element.endBinding), point: end, arrow: element.endArrowhead != nil),
            route: route, color: paint(element.strokeColor, or: .black) ?? .black, lineWidth: lineWidth(element))
        connector.dash = dash(element)
        connector.label = labels[element.id]?.words
        return .connector(connector)
    }

    private func outline(_ points: [Point], _ element: ExcalidrawElement) -> Item.Content? {
        let frame = box(points)
        guard frame.width > 0 || frame.height > 0 else { return nil }
        let unit = Rect(x: 0, y: 0, width: 1, height: 1)
        var path = points.enumerated().map { index, point in
            let p = frame.map(point, to: unit)
            return index == 0 ? PathElement.move(x: p.x, y: p.y) : .line(x: p.x, y: p.y)
        }
        let closed = points[0].distance(to: points[points.count - 1]) < 1
        if closed { path.append(.close) }
        var shape = styled(.custom, frame, element)
        shape.path = path
        if !closed { shape.fill = nil }
        return .shape(shape)
    }

    /// The item an arrow end is bound to, if that element becomes something an arrow can attach to.
    private func target(_ binding: ExcalidrawElement.Binding?) -> UUID? {
        guard let name = binding?.elementId, var element = byID[name] else { return nil }
        if let container = element.containerId.flatMap({ byID[$0] }), labels[container.id]?.id == element.id {
            element = container
        }
        guard !element.isLinear, content(for: element) != nil else { return nil }
        return ids[element.id]
    }

    private func ink(_ element: ExcalidrawElement) -> Item.Content? {
        let points = element.points ?? []
        guard !points.isEmpty, let color = paint(element.strokeColor, or: .black) else { return nil }
        let base = lineWidth(element) * Self.freedrawScale
        let pressures = element.simulatePressure == false ? element.pressures ?? [] : []
        var stroke = Stroke(
            inkType: "com.apple.ink.pen", color: color, createdAt: 0,
            transform: .init(a: 1, b: 0, c: 0, d: 1, tx: element.x, ty: element.y),
            randomSeed: element.seed.flatMap(UInt32.init(exactly:)) ?? 0,
            points: points.enumerated().map { index, p in
                let pressure = index < pressures.count ? min(max(pressures[index], 0), 1) : 0.5
                let width = base * (0.5 + pressure)
                return StrokePoint(
                    x: p[0], y: p[1], timeOffset: Double(index) / 100, width: width, height: width, opacity: 1,
                    force: pressure, azimuth: 0, altitude: .pi / 2, secondaryScale: 1, threshold: 0)
            })
        if let angle = element.angle, angle != 0 {
            stroke.rotate(by: angle, around: box(stroke.boardPoints).center)
        }
        return .ink([stroke])
    }

    // MARK: Style

    /// `nil` means not painted; an unreadable colour falls back.
    private func paint(_ color: String?, or fallback: RGBA?) -> RGBA? {
        guard let color else { return fallback }
        return color == "transparent" ? nil : RGBA(cssHex: color) ?? fallback
    }

    private func lineWidth(_ element: ExcalidrawElement) -> Double {
        min(max(element.strokeWidth ?? 2, 0.5), 100)
    }

    private func dash(_ element: ExcalidrawElement) -> LineDash? {
        element.strokeStyle.flatMap(LineDash.init(rawValue:)).flatMap { $0 == .solid ? nil : $0 }
    }

    private func style(_ element: ExcalidrawElement) -> TextStyle {
        let alignment: TextStyle.Alignment =
            switch element.textAlign {
            case "center": .center
            case "right": .trailing
            default: .leading
            }
        // Excalidraw numbers its fonts; only the ones with a system equivalent are matched.
        let font: String? =
            switch element.fontFamily {
            case 2: "Helvetica"
            case 3, 8: "Menlo"
            default: nil
            }
        return TextStyle(
            size: min(max(element.fontSize ?? 20, 1), 1_000), alignment: alignment,
            color: paint(element.strokeColor, or: .black) ?? .black, font: font)
    }
}
