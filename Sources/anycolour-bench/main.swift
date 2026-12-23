import AnyColourCanvas
import AnyColourCore
import Foundation
import PencilKit

// Spike 1: what does it cost to redraw per-item ink bitmaps after a zoom change, and to save?
// Usage: swift run -c release anycolour-bench [strokeCount ...]   (default: 10000 50000)

private let viewport = CGSize(width: 1_180, height: 820)  // iPad (A16), landscape points
private let screenScale: CGFloat = 2
private let spacing = 40.0  // one handwriting-sized stroke per cell
private let perItemLimit = 2_000

private func stroke(originX: Double, originY: Double) -> Stroke {
    Stroke(
        inkType: PKInk.InkType.pen.rawValue, color: RGBA(r: 0, g: 0, b: 0), createdAt: 1_700_000_000,
        randomSeed: 1,
        points: (0..<20).map { i in
            let t = Double(i)
            return StrokePoint(
                x: originX + t * 1.5, y: originY + 10 + 8 * sin(t / 2), timeOffset: t / 120,
                width: 3, height: 3, opacity: 1, force: 1, azimuth: 0.5, altitude: 1,
                secondaryScale: 1, threshold: 0)
        })
}

/// A square-ish board of strokes, committed as items of `perItem` neighbouring strokes.
private func board(strokes count: Int, perItem: Int) -> Board {
    let side = Int(Double(perItem).squareRoot().rounded(.up))  // strokes per item edge
    let itemsPerRow = max(1, Int((Double(count) / Double(perItem)).squareRoot().rounded(.up)))
    let items = stride(from: 0, to: count, by: perItem).enumerated().map { index, start in
        let column = Double(index % itemsPerRow * side), row = Double(index / itemsPerRow * side)
        let strokes = (0..<min(perItem, count - start)).map { n in
            stroke(originX: (column + Double(n % side)) * spacing, originY: (row + Double(n / side)) * spacing)
        }
        return Item(content: .ink(strokes))
    }
    return Board(title: "bench", items: items)
}

private func footprintMB() -> Double {
    var info = task_vm_info_data_t()
    var size = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { words in
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), words, &size)
        }
    }
    return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : .nan
}

@MainActor
private func seconds(_ body: () async throws -> Void) async rethrows -> Double {
    let clock = ContinuousClock()
    let start = clock.now
    try await body()
    let parts = (clock.now - start).components
    return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
}

@MainActor
private func raster(_ drawing: PKDrawing, _ rect: CGRect, _ scale: CGFloat) -> CGImage {
    autoreleasepool {
        let image = InkRenderer.image(drawing, in: rect, scale: scale)!
        _ = image.dataProvider?.data  // force the raster; the image may be lazy
        return image
    }
}

private func megabytes(_ images: [CGImage]) -> Double {
    Double(images.reduce(0) { $0 + $1.bytesPerRow * $1.height }) / 1_048_576
}

/// Redraw cost after a zoom change, centred on the board.
@MainActor
private func reportZoom(_ zoom: CGFloat, drawings: [(drawing: PKDrawing, bounds: CGRect)], extent: CGRect) async {
    let size = CGSize(width: viewport.width / zoom, height: viewport.height / zoom)
    let visible = CGRect(
        x: extent.midX - size.width / 2, y: extent.midY - size.height / 2, width: size.width, height: size.height)
    let shown = drawings.filter { $0.bounds.intersects(visible) }
    var line = String(format: "  zoom %5.3f: %6d items visible", zoom, shown.count)

    // One bitmap per item. Skipped when it would take minutes.
    if shown.count <= perItemLimit {
        var cache: [CGImage] = []
        let time = await seconds {
            for (drawing, bounds) in shown { cache.append(raster(drawing, bounds, zoom * screenScale)) }
        }
        line += String(format: " | per item %8.1f ms %6.1f MB", time * 1_000, megabytes(cache))
    } else {
        line += " | per item        skipped  "
    }

    // All visible ink merged into one draw, split into a grid of tiles.
    for tiles in [1, 4] {
        var cache: [CGImage] = []
        let time = await seconds {
            let tile = CGSize(width: size.width / CGFloat(tiles), height: size.height / CGFloat(tiles))
            for index in 0..<(tiles * tiles) {
                let origin = CGPoint(
                    x: visible.minX + CGFloat(index % tiles) * tile.width,
                    y: visible.minY + CGFloat(index / tiles) * tile.height)
                let rect = CGRect(origin: origin, size: tile)
                let strokes = shown.filter { $0.bounds.intersects(rect) }.flatMap(\.drawing.strokes)
                cache.append(raster(PKDrawing(strokes: strokes), rect, zoom * screenScale))
            }
        }
        line += String(format: " | %2d tile(s) %7.1f ms %5.1f MB", tiles * tiles, time * 1_000, megabytes(cache))
    }
    print(line + String(format: " | process %4.0f MB", footprintMB()))
}

private func reportPersistence(_ board: Board) async throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
    defer { try? FileManager.default.removeItem(at: url) }
    let store = BoardStore(url: url)
    let first = try await seconds { try await store.save(board) }
    var edited = board
    edited.items.append(Item(content: .ink([stroke(originX: 0, originY: 0)])))
    let again = try await seconds { try await store.save(edited) }
    let load = try await seconds { _ = try await BoardStore(url: url).load() }
    let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
    let total = (files?.allObjects ?? [])
        .compactMap { entry in
            (entry as? URL).flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
        }
        .reduce(0, +)
    print(
        String(
            format: "  first save %.0f ms, save after one new stroke %.0f ms, load %.0f ms, %.1f MB on disk",
            first * 1_000, again * 1_000, load * 1_000, Double(total) / 1_048_576))
}

private func report(strokes count: Int, perItem: Int) async throws {
    let sample = board(strokes: count, perItem: perItem)

    let drawings: [(drawing: PKDrawing, bounds: CGRect)] = sample.items.compactMap { item in
        guard case .ink(let strokes) = item.content else { return nil }
        let drawing = InkRenderer.drawing(strokes)
        return (drawing, drawing.bounds)
    }
    let extent = drawings.reduce(CGRect.null) { $0.union($1.bounds) }
    let fit = min(viewport.width / extent.width, viewport.height / extent.height)

    print("\n\(count) strokes, \(perItem) per item (\(sample.items.count) items)")
    for zoom in [2, 1, 0.5, 0.25, fit] as [CGFloat] {
        await reportZoom(zoom, drawings: drawings, extent: extent)
    }
    try await reportPersistence(sample)
}

let requested = CommandLine.arguments.dropFirst().compactMap { Int($0) }

for strokes in requested.isEmpty ? [10_000, 50_000] : requested {
    for perItem in [1, 16, 100] {
        try await report(strokes: strokes, perItem: perItem)
    }
}
