import AnyColourCore
import Foundation
import UniformTypeIdentifiers

/// A file another app has handed over, read and ready for a board. It comes from a stranger.
package enum Arrival: Sendable {
    /// One of this app's own boards, still where it was found.
    case board(URL)
    case drawing(ImportedDrawing)
    /// A note for each row.
    case rows(RowList)
    /// Shapes for the person's own, still to be checked.
    case shapes(Data)
    case item(Incoming)

    private static let boardExtension = "anycolour"
    private static let markdown = UTType("net.daringfireball.markdown")

    /// Reads the file, which can take a while. `nil` when nothing can be made of it.
    package static func read(_ url: URL) -> Self? {
        let kind = url.pathExtension.lowercased()
        if kind == boardExtension { return .board(url) }
        guard let incoming = Incoming.file(at: url), case .file(let data, let name) = incoming else { return nil }
        if kind == ShapeShelf.fileExtension { return .shapes(data) }
        if ImportedDrawing.fileExtensions.contains(kind) {
            guard let drawing = try? ImportedDrawing(data, fileExtension: kind), !drawing.isEmpty else { return nil }
            return .drawing(drawing)
        }
        if let rows = incoming.rows { return .rows(rows) }
        if let address = address(in: data, fileExtension: kind) { return .item(.link(address)) }
        if let words = words(in: data, type: UTType(filenameExtension: kind)) { return .item(.text(words)) }
        return data.isEmpty ? nil : .item(.file(data, name: name))
    }

    /// The words of a plain text file. Longer ones stay whole, as a file card.
    private static func words(in data: Data, type: UTType?) -> String? {
        guard let type, type.conforms(to: .plainText) || type == markdown,
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
            !text.isEmpty, text.count <= Incoming.textLimit
        else { return nil }
        return text
    }

    /// Where a saved web address points: Safari's `.webloc`, or the `.url` that Windows makes.
    private static func address(in data: Data, fileExtension: String) -> URL? {
        struct Webloc: Decodable {
            enum CodingKeys: String, CodingKey { case address = "URL" }
            var address: String
        }
        var address: String?
        switch fileExtension {
        case "webloc":
            address = (try? PropertyListDecoder().decode(Webloc.self, from: data))?.address
        case "url":
            address = String(data: data, encoding: .utf8)?.split(whereSeparator: \.isNewline)
                .first { $0.lowercased().hasPrefix("url=") }.map { String($0.dropFirst("url=".count)) }
        default: return nil
        }
        guard case .link(let url) = Incoming.of(ink: nil, image: nil, pdf: nil, url: nil, text: address) else {
            return nil
        }
        return url
    }
}

/// Files waiting to be taken in.
struct ArrivalQueue {
    /// Where the system leaves this app its own copies of files opened from other apps.
    ///
    /// Only on iPad: on a Mac the person may well keep a folder of their own called Inbox.
    static var systemInboxes: [URL] {
        #if os(iOS)
            let name = "\(Bundle.main.bundleIdentifier ?? "")-Inbox"
            return [URL.documentsDirectory.appending(path: "Inbox"), URL.temporaryDirectory.appending(path: name)]
        #else
            []
        #endif
    }

    var waiting: [URL] = []
    var task: Task<Void, Never>?
    var inboxes = systemInboxes

    /// Deletes `url` if it is a copy made for this app. A file opened where it lives is never touched.
    func discard(_ url: URL) {
        let folder = url.standardizedFileURL.deletingLastPathComponent().resolvingSymlinksInPath().path
        guard inboxes.contains(where: { $0.resolvingSymlinksInPath().path == folder }) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
