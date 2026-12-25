import AnyColourCanvas
import AnyColourCore
import Foundation
import UniformTypeIdentifiers

extension Incoming {
    /// Reads what a drop or an iPad paste offers. Every load is started before this returns, because
    /// a drop only hands its data over while it is being performed.
    @MainActor
    static func load(_ providers: [NSItemProvider]) -> Task<[Incoming], Never> {
        let offers = providers.prefix(itemLimit).map(Offer.init)
        return Task {
            var found: [Incoming] = []
            for offer in offers {
                if let one = await offer.value() { found.append(one) }
            }
            return found
        }
    }

    /// The words that were copied, just as they are. `nil` when it is files, which have names.
    @MainActor
    static func loadWords(_ providers: [NSItemProvider]) -> Task<String?, Never> {
        let isFile = providers.contains { $0.suggestedName != nil }
        let offers = isFile ? [] : providers.prefix(itemLimit).map(Offer.string)
        return Task {
            var words: [String] = []
            for offer in offers {
                if let some = await Offer.first(offer) { words.append(some) }
            }
            return words.isEmpty ? nil : words.joined(separator: "\n")
        }
    }
}

/// The forms one dropped thing is offered in, each already being loaded.
private struct Offer: Sendable {
    private let ink, image, pdf, file: AsyncStream<Data?>
    private let url: AsyncStream<URL?>
    private let text: AsyncStream<String?>
    /// Set when the thing is a file.
    private let name: String?

    @MainActor
    init(_ provider: NSItemProvider) {
        let types = provider.registeredContentTypes
        let kind = types.first { $0.conforms(to: .data) && !$0.conforms(to: .url) }
        name = provider.suggestedName.map { Self.filename($0, kind) }
        ink = Self.data(provider, Stroke.pasteboardType)
        image = Self.data(provider, UTType.image.identifier)
        pdf = Self.data(provider, UTType.pdf.identifier)
        file = Self.data(provider, name == nil ? nil : kind?.identifier)
        url = Self.url(provider)
        text = Self.string(provider)
    }

    func value() async -> Incoming? {
        let link = await Self.first(url)
        if let link, link.isFileURL { return Incoming.file(at: link) }
        if let strokes = await Self.first(ink).map(Stroke.strokes(fromPencilKit:)), !strokes.isEmpty {
            return .ink(strokes)
        }
        // A named thing with no address is a file, even when its bytes are words.
        if let name, link == nil, let data = await Self.first(file) { return .file(data, name: name) }
        return await Incoming.of(
            ink: nil, image: Self.first(image), pdf: Self.first(pdf), url: link, text: Self.first(text))
    }

    private static func filename(_ name: String, _ type: UTType?) -> String {
        guard URL(filePath: name).pathExtension.isEmpty, let suffix = type?.preferredFilenameExtension else {
            return name
        }
        return "\(name).\(suffix)"
    }

    static func first<T: Sendable>(_ stream: AsyncStream<T?>) async -> T? {
        for await value in stream { return value }
        return nil
    }

    @MainActor
    private static func data(_ provider: NSItemProvider, _ type: String?) -> AsyncStream<Data?> {
        let (stream, continuation) = AsyncStream<Data?>.makeStream()
        guard let type, provider.hasItemConformingToTypeIdentifier(type) else {
            continuation.finish()
            return stream
        }
        _ = provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
            continuation.yield(data.flatMap { $0.count <= Incoming.byteLimit ? $0 : nil })
            continuation.finish()
        }
        return stream
    }

    @MainActor
    private static func url(_ provider: NSItemProvider) -> AsyncStream<URL?> {
        let (stream, continuation) = AsyncStream<URL?>.makeStream()
        guard provider.canLoadObject(ofClass: URL.self) else {
            continuation.finish()
            return stream
        }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            continuation.yield(url)
            continuation.finish()
        }
        return stream
    }

    @MainActor
    static func string(_ provider: NSItemProvider) -> AsyncStream<String?> {
        let (stream, continuation) = AsyncStream<String?>.makeStream()
        guard provider.canLoadObject(ofClass: String.self) else {
            continuation.finish()
            return stream
        }
        _ = provider.loadObject(ofClass: String.self) { text, _ in
            continuation.yield(text)
            continuation.finish()
        }
        return stream
    }
}
