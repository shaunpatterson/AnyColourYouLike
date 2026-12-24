import CryptoKit
import Foundation

/// Where the app puts files that other parts of the system have to read: previews, recordings and copies to send.
/// They can show what is on a locked board, so they go when the board closes, and whatever a killed app left
/// behind goes when it next starts.
struct Scratch: Sendable {
    let folder: URL

    /// Apart from those of other libraries, so that starting one does not disturb another.
    init(for library: URL) {
        let name = SHA256.hash(data: Data(library.standardizedFileURL.path.utf8)).prefix(8)
            .map { String($0, radix: 16) }.joined(separator: "-")
        folder = URL.temporaryDirectory.appending(path: "AnyColour-\(name)", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
    }

    private var previews: URL { folder.appending(path: "previews", directoryHint: .isDirectory) }

    /// A new, empty folder.
    func makeFolder() throws -> URL { try make(folder.appending(path: UUID().uuidString)) }

    func makePreviewFolder(for asset: String) throws -> URL { try make(previews.appending(path: asset)) }

    func removePreviews() { try? FileManager.default.removeItem(at: previews) }

    private func make(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
