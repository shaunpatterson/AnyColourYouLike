import Foundation

/// Writes a file from beginning to end, noticing when the disk is full or gone. Whoever makes the bytes, such as
/// Core Graphics, often cannot pass an error on, so the first one is kept until `finish`.
package final class FileSink {
    /// Core Graphics writes a few bytes at a time.
    private static let bufferSize = 1 << 18

    private let descriptor: Int32
    private var buffer: [UInt8] = []
    private var trouble: WriteError?

    package init(_ url: URL) throws {
        descriptor = open(url.path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o644)
        guard descriptor >= 0 else { throw WriteError.last }
        buffer.reserveCapacity(Self.bufferSize)
    }

    deinit { close(descriptor) }

    /// Returns whether everything so far could be written.
    @discardableResult
    package func write(_ bytes: UnsafeRawBufferPointer) -> Bool {
        if buffer.count + bytes.count > Self.bufferSize { empty() }
        if bytes.count > Self.bufferSize { put(bytes) } else if trouble == nil { buffer.append(contentsOf: bytes) }
        return trouble == nil
    }

    private func empty() {
        buffer.withUnsafeBytes { put($0) }
        buffer.removeAll(keepingCapacity: true)
    }

    private func put(_ bytes: UnsafeRawBufferPointer) {
        var left = bytes[...]
        while trouble == nil, !left.isEmpty {
            let count = Foundation.write(descriptor, UnsafeRawBufferPointer(rebasing: left).baseAddress, left.count)
            if count > 0 {
                left = left.dropFirst(count)
            } else if errno != EINTR {
                trouble = .last
            }
        }
    }

    package func write(_ text: String) throws {
        var text = text
        _ = text.withUTF8 { write(UnsafeRawBufferPointer($0)) }
        try check()
    }

    package func check() throws {
        if let trouble { throw trouble }
    }

    /// Lets others read what has been written so far.
    package func flush() throws {
        empty()
        try check()
    }

    /// Makes sure that everything is on the disk: a server may only say then that it is full.
    package func finish() throws {
        try flush()
        guard fsync(descriptor) == 0 else { throw WriteError.last }
    }
}

/// A file that takes its name only once it is whole.
package enum StagedFile {
    /// `write` makes the file at the place it is given. If that fails or is cancelled, nothing is left behind.
    package static func make<T>(_ url: URL, _ write: (URL) async throws -> T) async throws -> T {
        let staged = url.deletingLastPathComponent().appending(path: ".\(UUID().uuidString).tmp")
        do {
            let result = try await write(staged)
            try Task.checkCancellation()
            guard rename(staged.path, url.path) == 0 else { throw WriteError.last }
            return result
        } catch {
            try? FileManager.default.removeItem(at: staged)
            throw error
        }
    }
}
