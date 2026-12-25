import Foundation

// How long the things people do on a large board take. Usage:
//
//     swift run -c release anycolour-bench            every step on mixed boards and on 50,000 strokes
//     swift run -c release anycolour-bench 5000       the same on one mixed board of 5,000 items
//     swift run -c release anycolour-bench strokes 50000   on nothing but ink
//     swift run -c release anycolour-bench graphs   on 50 graphs of functions
//     swift run -c release anycolour-bench app        the same steps through the whole app in a window
//     swift run -c release anycolour-bench quiet      how busy the app is when left alone, and for each stroke written
//     swift run -c release anycolour-bench export     only writing them as PDF, PNG and SVG
//     swift run -c release anycolour-bench copies     closing a board of which a readable copy is kept
//     swift run -c release anycolour-bench todo       opening the To Do list of 500 boards
//     swift run -c release anycolour-bench ink 10000  what PencilKit charges to draw and save bare strokes
//     swift run -c release anycolour-bench check      fails if a step has become slower on large boards than on small

let arguments = CommandLine.arguments.dropFirst()
let sizes = arguments.compactMap { Int($0) }

if arguments.contains("check") {
    exit(try await Growth.check() ? EXIT_SUCCESS : EXIT_FAILURE)
} else if arguments.contains("todo") {
    try await ToDoSteps.report()
} else if arguments.contains("copies") {
    for size in sizes.isEmpty ? [5_000] : sizes { try await CopySteps.report(SampleBoards.mixed(items: size)) }
} else if arguments.contains("quiet") {
    for size in sizes.isEmpty ? [50, 5_000, 20_000] : sizes {
        try await AppSteps.reportQuiet(SampleBoards.mixed(items: size))
    }
} else if arguments.contains("ink") {
    for strokes in sizes.isEmpty ? [10_000, 50_000] : sizes {
        for perItem in [1, 16, 100] { try await reportInk(strokes: strokes, perItem: perItem) }
    }
} else if arguments.contains("graphs") {
    let board = SampleBoards.graphs(sizes.first ?? 50)
    try await CanvasSteps.report(board)
    try await ExportSteps.report(board)
} else {
    let perDrawing = 32
    let onlyInk = arguments.contains("strokes")
    var boards = (sizes.isEmpty ? [1_000, 5_000, 20_000] : sizes).map { size in
        onlyInk ? SampleBoards.ink(strokes: size, perItem: perDrawing) : SampleBoards.mixed(items: size)
    }
    if sizes.isEmpty { boards.append(SampleBoards.ink(strokes: 50_000, perItem: perDrawing)) }
    for board in boards {
        if arguments.contains("export") {
            try await ExportSteps.report(board)
        } else if arguments.contains("app") {
            try await AppSteps.report(board)
        } else {
            try await CanvasSteps.report(board)
            try await ExportSteps.report(board)
        }
    }
    if sizes.isEmpty, !onlyInk, !arguments.contains("app") { try await ToDoSteps.report() }
}
