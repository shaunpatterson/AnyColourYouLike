import AnyColourCanvas
import AnyColourCore
import Foundation
import UniformTypeIdentifiers

/// The pasteboard shared with other apps.
@MainActor
protocol SystemPasteboard {
    /// Whether the newest thing copied anywhere is items from a board.
    var holdsBoardItems: Bool { get }
    func contents() async -> [Incoming]
    /// Whether there may be words to read, or a file of them. Asking is silent, also on an iPad.
    var mayHoldWords: Bool { get }
    /// The words just as they were copied, tabs and all, however long. `nil` when it is files.
    func words() async -> String?
    /// Notes that board items were just copied, offering their words to other apps.
    func claimForBoardItems(text: String)
    func write(png: Data)
    func write(text: String)
}

/// One thing pasted or dropped from another app. It comes from a stranger, so it is bounded.
package enum Incoming: Equatable, Sendable {
    case image(Data)
    /// Handwriting, which stays handwriting.
    case ink([Stroke])
    case pdf(Data)
    case text(String)
    case link(URL)
    case file(Data, name: String)

    static let boardItemsType = "io.github.shaunpatterson.anycolour.items"
    package static let textLimit = 10_000
    static let addressLimit = 2_048
    static let byteLimit = 100_000_000
    static let itemLimit = 50

    /// Picks what one thing is meant to be from the forms it is offered in.
    static func of(ink: Data?, image: Data?, pdf: Data?, url: URL?, text: String?) -> Self? {
        // Whoever copies ink adds a picture of it for other apps.
        if let strokes = ink.map(Stroke.strokes(fromPencilKit:)), !strokes.isEmpty { return .ink(strokes) }
        let words = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let address = webAddress(words)
        let picture = image.map(Self.image) ?? pdf.map(Self.pdf)
        // Office apps add a picture of the words to copied words; a copied web image adds only its address.
        if let picture, words.isEmpty || address != nil { return picture }
        if let url, isWeb(url) { return .link(url) }
        if let address { return .link(address) }
        return words.isEmpty ? picture : .text(String(words.prefix(textLimit)))
    }

    /// The contents of a file another app pointed at. Folders and very large files are refused.
    static func file(at url: URL) -> Self? {
        guard url.isFileURL else { return nil }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
            values.isRegularFile == true, let size = values.fileSize, size <= byteLimit,
            let data = try? Data(contentsOf: url)
        else { return nil }
        return .file(data, name: url.lastPathComponent)
    }

    /// `text` as an `http` or `https` address, when that is all it is.
    private static func webAddress(_ text: String) -> URL? {
        guard text.utf8.count <= addressLimit, !text.contains(where: \.isWhitespace), let url = URL(string: text),
            isWeb(url)
        else { return nil }
        return url
    }

    private static func isWeb(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return (scheme == "http" || scheme == "https") && url.host()?.isEmpty == false
            && url.absoluteString.utf8.count <= addressLimit
    }
}
