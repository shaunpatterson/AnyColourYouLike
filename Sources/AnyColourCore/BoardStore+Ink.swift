import Foundation
import Synchronization

extension BoardStore {
    /// Reads and checks chunks of ink on every core: this is nearly all the work of opening a board.
    /// The results are in the order of `names`.
    func readInk(_ names: [String]) -> [Result<[Stroke], any Error>] {
        let files = files
        let read = Mutex<[Int: Result<[Stroke], any Error>]>([:])
        DispatchQueue.concurrentPerform(iterations: names.count) { i in
            let result = Result { try Self.ink(named: names[i], in: files) }
            read.withLock { $0[i] = result }
        }
        return read.withLock { read in names.indices.compactMap { read[$0] } }
    }

    private static func ink(named name: String, in files: BoardFiles) throws -> [Stroke] {
        try validate(name)
        let chunk = try files.read(chunkPath(name))
        guard hash(chunk) == name else { throw BoardStoreError.corruptChunk(name) }
        try requireBounded(chunk)
        return try JSONDecoder().decode([Stroke].self, from: chunk)
    }
}
