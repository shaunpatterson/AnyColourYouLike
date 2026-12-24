import Foundation
import Synchronization

extension BoardStore {
    /// Reads and checks chunks of ink on every core: this is nearly all the work of opening a board.
    /// The results are in the order of `names`.
    func readInk(_ names: [String]) -> [Result<[Stroke], any Error>] {
        let chunks = names.map { ($0, chunkURL($0)) }
        let read = Mutex<[Int: Result<[Stroke], any Error>]>([:])
        DispatchQueue.concurrentPerform(iterations: chunks.count) { i in
            let (name, url) = chunks[i]
            let result = Result { try Self.ink(named: name, at: url) }
            read.withLock { $0[i] = result }
        }
        return read.withLock { read in chunks.indices.compactMap { read[$0] } }
    }

    private static func ink(named name: String, at url: URL) throws -> [Stroke] {
        try validate(name)
        let chunk = try Data(contentsOf: url)
        guard hash(chunk) == name else { throw BoardStoreError.corruptChunk(name) }
        try requireBounded(chunk)
        return try JSONDecoder().decode([Stroke].self, from: chunk)
    }
}
