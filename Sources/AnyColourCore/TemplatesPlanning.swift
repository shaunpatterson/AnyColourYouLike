import Foundation

extension TemplateBuilder {
    static func kanban(_ b: inout TemplateBuilder) {
        let columns = [
            ("To Do", ["Write the brief", "Collect feedback", "Plan the launch"]),
            ("Doing", ["Build the prototype"]),
            ("Done", ["Kick-off meeting"]),
        ]
        for (i, column) in columns.enumerated() {
            let x = Double(i) * 260
            b.shape(.roundedRectangle, Rect(x: x, y: 0, width: 240, height: 480), "", fill: Tint.gray)
            b.heading(Rect(x: x + 16, y: 12, width: 208, height: 32), column.0, size: 20, color: ink)
            b.example { b in
                for (row, note) in column.1.enumerated() {
                    b.sticky(Rect(x: x + 20, y: 60 + Double(row) * 132, width: 200, height: 116), note, color: .yellow)
                }
            }
        }
    }

    static func weeklyPlanner(_ b: inout TemplateBuilder) {
        b.heading(Rect(x: 0, y: 0, width: 960, height: 40), "Week of …", size: 28)
        let times = ["Morning", "Afternoon", "Evening"].map { [$0] + Array(repeating: "", count: weekdays.count) }
        b.table(Rect(x: 0, y: 56, width: 960, height: 420), [[""] + weekdays] + times)
        b.sticky(Rect(x: 0, y: 496, width: 300, height: 160), "Top priorities\n1.\n2.\n3.", color: .yellow)
        b.sticky(Rect(x: 320, y: 496, width: 300, height: 160), "Notes", color: Tint.blue)
        // A column and a row of the table are 120 by 105.
        let plans = [("Dentist at 10", 2, 1), ("Swimming", 4, 2), ("Dinner with Sam", 5, 3), ("Long walk", 7, 1)]
        b.example { b in
            for (plan, column, row) in plans {
                b.sticky(
                    Rect(x: Double(column) * 120 + 10, y: 56 + Double(row) * 105 + 20, width: 100, height: 64), plan,
                    color: Tint.green)
            }
        }
    }

    static func timeline(_ b: inout TemplateBuilder) {
        var previous: UUID?
        for i in 0..<5 {
            let x = Double(i) * 200
            b.heading(Rect(x: x, y: 0, width: 160, height: 28), "Date \(i + 1)", size: 17)
            let dot = b.shape(.ellipse, Rect(x: x + 64, y: 44, width: 32, height: 32), "", fill: .blue)
            b.example { b in
                let note = b.sticky(Rect(x: x, y: 120, width: 160, height: 110), "Milestone \(i + 1)", color: .yellow)
                b.branch(dot, note)
            }
            if let previous { b.arrow(previous, dot, label: nil) }
            previous = dot
        }
    }

    static func habitTracker(_ b: inout TemplateBuilder) {
        b.heading(Rect(x: 0, y: 0, width: 760, height: 40), "Habit Tracker", size: 28)
        let habits = ["Read", "Exercise", "Drink water", "Sleep 8 hours", ""]
        let rows = habits.map { [$0] + Array(repeating: "", count: weekdays.count) }
        b.table(Rect(x: 0, y: 56, width: 760, height: 288), [["Habit"] + weekdays] + rows)
    }

    static func retrospective(_ b: inout TemplateBuilder) {
        let columns = [
            ("What went well", Tint.green, "We shipped on time"),
            ("What could be better", Tint.red, "Reviews took too long"),
            ("Actions", Tint.blue, "Agree a review rota"),
        ]
        for (i, column) in columns.enumerated() {
            let x = Double(i) * 300
            b.shape(.roundedRectangle, Rect(x: x, y: 0, width: 280, height: 440), "", fill: column.1)
            b.heading(Rect(x: x + 12, y: 12, width: 256, height: 32), column.0, size: 20, color: ink)
            b.example { b in
                b.sticky(Rect(x: x + 40, y: 64, width: 200, height: 120), column.2, color: .yellow)
            }
            b.sticky(Rect(x: x + 40, y: 200, width: 200, height: 120), "", color: .yellow)
            b.section(column.0, Rect(x: x, y: 0, width: 280, height: 440))
        }
    }
}
