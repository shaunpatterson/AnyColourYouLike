import Foundation

extension TemplateBuilder {
    static func swot(_ b: inout TemplateBuilder) {
        let quadrants = [
            ("Strengths", Tint.green), ("Weaknesses", Tint.red),
            ("Opportunities", Tint.blue), ("Threats", Tint.yellow),
        ]
        b.quadrants(quadrants, at: Point(x: 0, y: 56))
        b.heading(Rect(x: 0, y: 0, width: 652, height: 40), "SWOT Analysis", size: 28)
    }

    static func eisenhower(_ b: inout TemplateBuilder) {
        let quadrants = [
            ("Do first", Tint.red), ("Schedule", Tint.blue),
            ("Delegate", Tint.yellow), ("Drop", Tint.gray),
        ]
        b.heading(Rect(x: 160, y: 0, width: 320, height: 32), "Urgent", size: 20)
        b.heading(Rect(x: 492, y: 0, width: 320, height: 32), "Not urgent", size: 20)
        b.heading(Rect(x: 0, y: 144, width: 148, height: 32), "Important", size: 17)
        b.heading(Rect(x: 0, y: 396, width: 148, height: 32), "Not important", size: 17)
        b.quadrants(quadrants, at: Point(x: 160, y: 40))
    }

    /// Four titled boxes, two by two, each with a bulleted list to fill in.
    private mutating func quadrants(_ titles: [(String, RGBA)], at corner: Point) {
        for (i, quadrant) in titles.enumerated() {
            let x = corner.x + Double(i % 2) * 332
            let y = corner.y + Double(i / 2) * 252
            shape(.roundedRectangle, Rect(x: x, y: y, width: 320, height: 240), "", fill: quadrant.1)
            heading(Rect(x: x + 12, y: y + 12, width: 296, height: 32), quadrant.0, size: 20, color: Self.ink)
            text(
                Rect(x: x + 16, y: y + 56, width: 288, height: 168), "Add a point",
                style: TextStyle(list: .bullet, color: Self.ink))
            section(quadrant.0, Rect(x: x, y: y, width: 320, height: 240))
        }
    }

    static func cornellNotes(_ b: inout TemplateBuilder) {
        b.text(
            Rect(x: 0, y: 0, width: 720, height: 40), "Topic:                                        Date:",
            style: TextStyle(size: 22, bold: true))
        let areas = [
            ("Cues and questions", Rect(x: 0, y: 52, width: 220, height: 560)),
            ("Notes", Rect(x: 220, y: 52, width: 500, height: 560)),
            ("Summary", Rect(x: 0, y: 612, width: 720, height: 160)),
        ]
        for (title, frame) in areas {
            b.outline(frame)
            b.heading(Rect(x: frame.x + 8, y: frame.y + 8, width: frame.width - 16, height: 28), title, size: 17)
        }
        b.example { b in
            b.text(
                Rect(x: 12, y: 96, width: 196, height: 180),
                "What does a plant need to make sugar?\n\nWhere does the oxygen come from?", style: TextStyle())
            b.text(
                Rect(x: 236, y: 96, width: 468, height: 220),
                "Photosynthesis happens in the green parts of a plant\nLight, water and carbon dioxide go in\n"
                    + "Sugar and oxygen come out", style: TextStyle(list: .bullet))
            b.text(
                Rect(x: 16, y: 656, width: 688, height: 60),
                "Plants use light to make their own food, and give off the oxygen we breathe.", style: TextStyle())
        }
    }

    static func meetingNotes(_ b: inout TemplateBuilder) {
        b.text(Rect(x: 0, y: 0, width: 640, height: 40), "Meeting Notes", style: TextStyle(size: 28, bold: true))
        b.text(Rect(x: 0, y: 48, width: 640, height: 56), "Date:\nAttendees:", style: TextStyle())
        let label = TextStyle(size: 20, bold: true)
        b.text(Rect(x: 0, y: 120, width: 640, height: 32), "Agenda", style: label)
        b.text(Rect(x: 0, y: 268, width: 640, height: 32), "Discussion and decisions", style: label)
        b.text(Rect(x: 0, y: 440, width: 640, height: 32), "Action items", style: label)
        let blank = Array(repeating: ["", "", ""], count: 3)
        b.table(Rect(x: 0, y: 480, width: 640, height: 176), [["Action", "Owner", "Due"]] + blank)
        b.example { b in
            b.text(
                Rect(x: 0, y: 156, width: 640, height: 96),
                "What we finished last week\nWhat is in the way\nAny other business", style: TextStyle(list: .numbered))
            b.text(
                Rect(x: 0, y: 304, width: 640, height: 120),
                "We open on the first Monday in May\nTwo quotes for the sign before we choose",
                style: TextStyle(list: .bullet))
        }
    }

    static func userStoryMap(_ b: inout TemplateBuilder) {
        let activities = [
            ("Discover", "Read about it", "See what it does"),
            ("Get started", "Create an account", "Import my work"),
            ("Use every day", "Make a board", "Share a board"),
        ]
        var previous: UUID?
        for (i, activity) in activities.enumerated() {
            let x = Double(i) * 240
            let head = b.shape(.roundedRectangle, Rect(x: x, y: 0, width: 200, height: 64), activity.0, fill: Tint.blue)
            b.example { b in
                b.sticky(Rect(x: x, y: 96, width: 200, height: 110), activity.1, color: .yellow)
                b.sticky(Rect(x: x, y: 270, width: 200, height: 110), activity.2, color: Tint.green)
            }
            if let previous { b.arrow(previous, head, label: nil) }
            previous = head
        }
        b.divider(from: Point(x: 0, y: 238), to: Point(x: 680, y: 238), label: "Release 1")
    }

    static func storyboard(_ b: inout TemplateBuilder) {
        for i in 0..<6 {
            let x = Double(i % 3) * 300
            let y = Double(i / 3) * 260
            b.outline(Rect(x: x, y: y, width: 280, height: 180))
            b.text(Rect(x: x, y: y + 188, width: 280, height: 52), "\(i + 1). What happens?", style: TextStyle())
            b.section("Panel \(i + 1)", Rect(x: x, y: y, width: 280, height: 240))
        }
    }
}
