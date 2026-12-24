import Foundation

extension TemplateBuilder {
    /// In steps of 20, so that the boxes lie on the lines of grid paper.
    static func problem(_ b: inout TemplateBuilder) {
        let parts = [
            (
                "What is asked?", Rect(x: 0, y: 0, width: 380, height: 180),
                "How long does a drive of 240 km take at 80 km/h?"
            ),
            ("What do I know?", Rect(x: 400, y: 0, width: 380, height: 180), "Distance: 240 km\nSpeed: 80 km/h"),
            (
                "Working", Rect(x: 0, y: 200, width: 780, height: 260),
                "speed = distance ÷ time\ntime = distance ÷ speed\ntime = 240 ÷ 80"
            ),
            ("Answer", Rect(x: 0, y: 480, width: 780, height: 120), "3 hours. Check: 3 × 80 = 240"),
        ]
        for (title, frame, example) in parts {
            b.outline(frame)
            let inside = frame.width - 40
            b.text(
                Rect(x: frame.x + 20, y: frame.y + 10, width: inside, height: 30), title,
                style: TextStyle(size: 20, bold: true))
            b.example { b in
                b.text(
                    Rect(x: frame.x + 20, y: frame.y + 60, width: inside, height: frame.height - 80), example,
                    style: TextStyle(size: 20))
            }
            b.section(title, frame)
        }
    }

    static func moodBoard(_ b: inout TemplateBuilder) {
        b.text(Rect(x: 0, y: 0, width: 780, height: 48), "Mood Board", style: TextStyle(size: 32, bold: true))
        let places = [
            Rect(x: 0, y: 64, width: 300, height: 340), Rect(x: 316, y: 64, width: 220, height: 162),
            Rect(x: 316, y: 242, width: 220, height: 162), Rect(x: 552, y: 64, width: 228, height: 340),
        ]
        for place in places { b.shape(.roundedRectangle, place, "Picture", fill: Tint.gray) }
        let colors = [
            RGBA(r: 0.93, g: 0.88, b: 0.8), RGBA(r: 0.85, g: 0.6, b: 0.45), RGBA(r: 0.55, g: 0.65, b: 0.55),
            RGBA(r: 0.25, g: 0.4, b: 0.5),
        ]
        b.example { b in
            for (i, color) in colors.enumerated() {
                b.shape(.ellipse, Rect(x: Double(i) * 96, y: 428, width: 80, height: 80), "", fill: color)
            }
            b.sticky(Rect(x: 400, y: 428, width: 180, height: 100), "Linen, oak and clay", color: Tint.yellow)
            b.text(
                Rect(x: 600, y: 428, width: 180, height: 100), "Calm\nWarm light\nRoom to breathe",
                style: TextStyle(size: 20, italic: true))
        }
    }

    static func trip(_ b: inout TemplateBuilder) {
        b.text(Rect(x: 0, y: 0, width: 1_020, height: 48), "Trip to …", style: TextStyle(size: 32, bold: true))
        let days = [["Train at 9:40", "Walk in the old town"], ["Boat to the island", "Fish market"], ["Museum"]]
        for (i, plans) in days.enumerated() {
            let day = Rect(x: Double(i) * 260, y: 64, width: 240, height: 440)
            b.shape(.roundedRectangle, day, "", fill: Tint.blue)
            b.heading(Rect(x: day.x + 16, y: 76, width: 208, height: 32), "Day \(i + 1)", size: 20, color: ink)
            b.example { b in
                for (row, plan) in plans.enumerated() {
                    b.sticky(
                        Rect(x: day.x + 20, y: 124 + Double(row) * 132, width: 200, height: 116), plan, color: .yellow)
                }
            }
            b.section("Day \(i + 1)", day)
        }
        b.shape(.roundedRectangle, Rect(x: 780, y: 64, width: 240, height: 440), "", fill: Tint.green)
        b.heading(Rect(x: 796, y: 76, width: 208, height: 32), "To pack", size: 20, color: ink)
        // Not a checklist, which would put somebody else's packing in the To Do list.
        b.example { b in
            b.text(
                Rect(x: 800, y: 124, width: 200, height: 200), "Passport\nCharger\nRain jacket\nA good book",
                style: TextStyle(list: .bullet, color: ink))
        }
    }

    // MARK: Game map

    private enum Land: String, CaseIterable {
        case water = "Water", plain = "Plain", forest = "Forest", hills = "Hills"

        var color: RGBA {
            switch self {
            case .water: RGBA(r: 0.62, g: 0.8, b: 0.95)
            case .plain: RGBA(r: 0.88, g: 0.92, b: 0.68)
            case .forest: RGBA(r: 0.55, g: 0.76, b: 0.52)
            case .hills: RGBA(r: 0.85, g: 0.72, b: 0.55)
            }
        }
    }

    static func gameMap(_ b: inout TemplateBuilder) {
        let rows = ["wwwpff", "wwppff", "wpppfh", "wwpphh", "wppfhh", "wwppfp", "wwwppp"]
        let lands: [Character: Land] = ["w": .water, "p": .plain, "f": .forest, "h": .hills]
        b.text(Rect(x: 80, y: 0, width: 400, height: 48), "Map of …", style: TextStyle(size: 32, bold: true))
        for (i, land) in Land.allCases.enumerated() {
            let middle = b.tile(row: i * 2, column: 7, land.color)
            b.text(
                Rect(x: middle.x + 50, y: middle.y - 16, width: 120, height: 32), land.rawValue,
                style: TextStyle(size: 20))
        }
        b.example { b in
            for (row, line) in rows.enumerated() {
                for (column, letter) in line.enumerated() {
                    if let land = lands[letter] { b.tile(row: row, column: column, land.color) }
                }
            }
            for (name, row, column, color) in [("A", 1, 3, RGBA.red), ("B", 4, 2, .purple)] {
                let middle = cell(row: row, column: column)
                b.shape(.ellipse, Rect(x: middle.x - 18, y: middle.y - 18, width: 36, height: 36), name, fill: color)
            }
        }
    }

    private static let cells = HexGrid(spacing: Board.gridSpacing)

    /// The middle of a cell of hexagon paper, counted from the top left corner of the map.
    private static func cell(row: Int, column: Int) -> Point {
        // Cells are 60 wide, rows are 52 apart, and every other row is half a cell to the right.
        let near = Point(x: 120 + Double(column * 60 + row % 2 * 30), y: 104 + Double(row * 52))
        return cells.center(nearest: near)
    }

    @discardableResult
    private mutating func tile(row: Int, column: Int, _ color: RGBA) -> Point {
        let middle = Self.cell(row: row, column: column)
        // The shape is as high as its frame, and narrower.
        let side = Self.cells.height
        shape(
            .hexagon, Rect(x: middle.x - side / 2, y: middle.y - side / 2, width: side, height: side), "", fill: color)
        return middle
    }
}
