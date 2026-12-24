import Foundation

extension TemplateBuilder {
    static func mindMap(_ b: inout TemplateBuilder) {
        let root = b.shape(.ellipse, Rect(x: 0, y: 140, width: 200, height: 96), "Central idea", fill: Tint.yellow)
        let topics = [
            ("Why", "What is better", Tint.blue), ("Who", "Who can help", Tint.green),
            ("How", "First step", Tint.purple),
        ]
        b.example { b in
            for (i, (name, about, tint)) in topics.enumerated() {
                let y = Double(i) * 160
                let topic = b.shape(
                    .roundedRectangle, Rect(x: 280, y: y, width: 180, height: 56), name, fill: tint)
                let detail = b.shape(
                    .roundedRectangle, Rect(x: 540, y: y, width: 160, height: 56), about, fill: tint)
                b.branch(root, topic)
                b.branch(topic, detail)
            }
        }
    }

    static func knowledgeMap(_ b: inout TemplateBuilder) {
        b.map(
            """
            Main: Water
            Detail: Sun, Wind
            Water -> Sea, Clouds, Rain, Rivers
            Sea -rises into-> Clouds
            Clouds -turn into-> Rain
            Rain -fills-> Rivers
            Rivers -flow to-> Sea
            Sun -- warms -- Sea
            Wind -- moves -- Clouds
            """, theme: .earth, kept: "Water")
    }

    static func flowchart(_ b: inout TemplateBuilder) {
        let start = b.shape(.ellipse, Rect(x: 20, y: 0, width: 160, height: 64), "Start", fill: Tint.green)
        let step = b.shape(.rectangle, Rect(x: 10, y: 124, width: 180, height: 80), "Do the work", fill: Tint.blue)
        let check = b.shape(.diamond, Rect(x: 0, y: 264, width: 200, height: 120), "Did it work?", fill: Tint.yellow)
        let fix = b.shape(.rectangle, Rect(x: 300, y: 284, width: 180, height: 80), "Fix the problem", fill: Tint.red)
        let end = b.shape(.ellipse, Rect(x: 20, y: 444, width: 160, height: 64), "End", fill: Tint.green)
        b.arrow(start, step, label: nil)
        b.arrow(step, check, label: nil)
        b.arrow(check, fix, label: "No")
        b.arrow(fix, step, label: "Retry")
        b.arrow(check, end, label: "Yes")
    }

    static func venn(_ b: inout TemplateBuilder) {
        let blue = RGBA(r: 0.25, g: 0.55, b: 0.96, a: 0.3)
        let orange = RGBA(r: 0.98, g: 0.6, b: 0.1, a: 0.3)
        b.heading(Rect(x: 0, y: 0, width: 240, height: 32), "Set A", size: 20)
        b.heading(Rect(x: 240, y: 0, width: 240, height: 32), "Set B", size: 20)
        b.shape(.ellipse, Rect(x: 0, y: 44, width: 320, height: 320), "", fill: blue)
        b.shape(.ellipse, Rect(x: 160, y: 44, width: 320, height: 320), "", fill: orange)
        b.heading(Rect(x: 180, y: 188, width: 120, height: 32), "Both", size: 17)
    }
}

extension TemplateBuilder {
    static func sequence(_ b: inout TemplateBuilder) { b.diagram(.example) }
}
