import AnyColourCore
import Foundation

public extension AppModel {
    /// Everything the system asks the app to open: links to boards, and files from other apps.
    @discardableResult
    func opened(_ url: URL) -> Task<Void, Never> {
        url.isFileURL ? receive(url) : Task { await handle(url) }
    }

    /// Takes in a file from another app. Several shared at once arrive one call after another, so they
    /// are gathered up and put on one board together.
    @discardableResult
    internal func receive(_ url: URL) -> Task<Void, Never> {
        arrivals.waiting.append(url)
        if let task = arrivals.task { return task }
        let task = Task {
            while !arrivals.waiting.isEmpty {
                let batch = arrivals.waiting
                arrivals.waiting = []
                await take(batch)
            }
            arrivals.task = nil
        }
        arrivals.task = task
        return task
    }
}

private extension AppModel {
    func take(_ urls: [URL]) async {
        var items: [Incoming] = []
        var drawings: [ImportedDrawing] = []
        var lists: [RowList] = []
        var boards: [URL] = []
        var unreadable: [String] = []
        for url in urls {
            let reading = Task.detached { Arrival.read(url) }
            switch await reading.value {
            case .board(let package): boards.append(package)
            case .drawing(let drawing): drawings.append(drawing)
            case .rows(let rows): lists.append(rows)
            case .shapes(let data): await take(shapes: data)
            case .item(let item): items.append(item)
            case nil: unreadable.append(url.lastPathComponent)
            }
        }
        await place(items, drawings, lists, from: urls)
        // Last, as each opens the board it brings.
        for package in boards { await importBoard(from: package) }
        urls.forEach(arrivals.discard)
        if !unreadable.isEmpty {
            error = "Could not open \(unreadable.formatted(.list(type: .and))). The file may be damaged or too large."
        }
    }

    /// Puts what several files held on one board, named after the first if there is none yet.
    func place(_ items: [Incoming], _ drawings: [ImportedDrawing], _ lists: [RowList], from urls: [URL]) async {
        guard !items.isEmpty || !drawings.isEmpty || !lists.isEmpty, let first = urls.first,
            await readyBoard(titled: first.deletingPathExtension().lastPathComponent)
        else { return }
        if !items.isEmpty { await place(items, at: clearCentre) }
        for drawing in drawings { await place(drawing, at: nil) }
        for rows in lists { place(rows, at: nil) }
    }

    /// Adds shapes from another person to one's own. They go on no board until they are wanted there.
    func take(shapes data: Data) async {
        await attempt {
            work.notice = LongTask.Notice(title: "Shapes Imported", message: try await importShapes(data))
        }
    }

    /// Makes sure an unlocked board is open: the one on screen, or else a new one.
    func readyBoard(titled title: String) async -> Bool {
        if let id = editor?.board.id {
            let boards = await library.boards()
            // Its owner unlocked it to look at, not for other apps to write on.
            if editor?.board.id == id, boards.first(where: { $0.id == id })?.locked != true { return true }
        }
        var made: UUID?
        await attempt {
            made = try await createBoard(titled: BoardLink.title(title) ?? "Untitled").id
            if let made { await open(made) }
        }
        return made != nil && editor?.board.id == made
    }

    /// The middle of the view, stepped aside from anything already centred there.
    var clearCentre: Point {
        var spot = visibleRect?.center ?? .zero
        let taken = editor?.board.visibleItems.map(\.bounds.center) ?? []
        while taken.contains(where: { $0.distance(to: spot) < 1 }) { (spot.x, spot.y) = (spot.x + 24, spot.y + 24) }
        return spot
    }
}
