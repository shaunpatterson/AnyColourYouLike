import AnyColourCanvas

func move(stroke: Stroke) -> Stroke {
    // ruleid: acyl-no-reread-rebuilt-stroke
    Stroke(stroke.pkStroke)
}

func capture(stroke: PKStroke) -> Stroke {
    // ok: acyl-no-reread-rebuilt-stroke
    Stroke(stroke)
}
