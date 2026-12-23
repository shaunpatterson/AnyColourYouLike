import Foundation

func save(data: Data, url: URL) throws {
    // ruleid: acyl-board-writes-are-atomic
    try data.write(to: url)
    // ok: acyl-board-writes-are-atomic
    try data.write(to: url, options: .atomic)
}
