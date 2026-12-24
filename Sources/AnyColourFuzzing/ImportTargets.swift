import AnyColourCanvas
import AnyColourCore
import AnyColourUI
import CoreGraphics
import Foundation

/// Things handed over by other apps.
@MainActor
enum ImportTargets {
    // MARK: Drawings

    static func interchange(_ choices: Choices, _ folder: URL) async throws {
        let kind = choices.pick(["excalidraw", "canvas"])
        let sample =
            switch choices.below(4) {
            case 1 where kind == "canvas" && choices.once(in: 200): InterchangeSamples.crowded
            case 1 where kind == "canvas": try JSONCanvas.export(choices.board())
            default: kind == "canvas" ? InterchangeSamples.canvas : InterchangeSamples.excalidraw
            }
        let bytes = try choices.damagedFile(sample)
        choices.note(bytes.text)
        guard let drawing = try? ImportedDrawing(bytes, fileExtension: kind), !drawing.isEmpty else { return }
        var items = drawing.items
        if let pictures = drawing.excalidraw {
            let good = ImportedPicture.read(pictures.files)
            items = pictures.items(placing: good.mapValues { PackageFiles.name(of: $0.data) }).items
        }
        let editor = Editor(board: Board(title: ""))
        editor.change { $0.items.append(contentsOf: items) }
        try Checks.canBeRead(editor.board, "as imported")
        try Checks.isSettled(editor, "as imported")
        try await Checks.survivesSaving(editor.board, choices, in: folder)
        for item in items {
            if case .link(let card) = item.content {
                let scheme = URL(string: card.url)?.scheme?.lowercased() ?? ""
                try require(["http", "https", "mailto"].contains(scheme), "an unsafe address was let in: \(card.url)")
            }
        }
        if choices.once(in: 8) { _ = FileTargets.drawn(editor.board) }
    }

    // MARK: Pictures

    static func picture(_ choices: Choices, _: URL) throws {
        let bytes: Data
        switch choices.below(4) {
        case 0: bytes = choices.damagedNumbers(choices.pick([Pictures.svg, Pictures.pdf]))
        case 1:
            let sides: [UInt32] = [1, 8_192, 20_000, 50_000, 1 << 20, 1 << 31, .max]
            bytes = Pictures.claiming(width: choices.pick(sides), height: choices.pick(sides))
        default: bytes = choices.damagedBytes(choices.pick(Pictures.all))
        }
        choices.note(bytes.count < 1_500 ? bytes.text : "\(bytes.count) bytes")
        if let read = ImportedPicture(bytes) {
            try require(read.pixels <= ImportedPicture.pixelLimit, "a picture of \(read.pixels) pixels was let in")
        }
        if let image = Exporter.decode(bytes) { try require(image.width > 0 && image.height > 0, "an empty picture") }
        guard let file = try? PDFFile(bytes) else { return }
        // A file can claim millions of pages.
        for page in 1...min(3, file.pageCount) {
            guard let size = file.size(ofPage: page) else { continue }
            try require(size.width > 0 && size.height > 0, "a page of \(size)")
            let picture = file.bitmap(ofPage: page, longest: 500)
            try require(max(picture?.width ?? 0, picture?.height ?? 0) == 500, "a page of a PDF became no picture")
        }
    }

    // MARK: Links and files

    static func arrival(_ choices: Choices, _ folder: URL) throws {
        if choices.below(2) == 0 {
            try link(choices)
            return
        }
        let samples: [(String, Data)] = [
            ("webloc", try webloc("https://example.com/")),
            ("webloc", Data(weblocXML.utf8)), ("url", Data("[InternetShortcut]\r\nURL=https://example.com/\r\n".utf8)),
            ("txt", Data(choices.words().utf8)), ("md", Data(choices.words().utf8)),
            ("canvas", InterchangeSamples.canvas),
            ("excalidraw", InterchangeSamples.excalidraw), ("pdf", Pictures.pdf), ("", Data()),
        ]
        let (kind, whole) = choices.pick(samples)
        let file = folder.appending(path: "Arrived").appendingPathExtension(kind)
        let bytes = choices.damagedBytes(whole)
        choices.note("\(kind): \(bytes.text)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try bytes.put(at: file)
        guard case .item(let item) = Arrival.read(file) else { return }
        if case .link(let url) = item {
            try require(["http", "https"].contains(url.scheme?.lowercased()), "an unsafe address was let in: \(url)")
        }
        if case .text(let text) = item { try require(text.count <= Incoming.textLimit, "a long text was let in") }
    }

    private static func link(_ choices: Choices) throws {
        let samples = [
            "anycolour://new", "anycolour://new?title=Plans", "anycolour://open?title=Plans",
            "anycolour://note?text=Milk%0AEggs", "AnyColour://NOTE/?text=%F0%9F%A5%9B",
        ]
        let bytes = choices.damagedBytes(Data(choices.pick(samples).utf8))
        let text = bytes.text + choices.pick(["", choices.words()])
        choices.note(text)
        guard let url = URL(string: text), let link = BoardLink(url) else { return }
        switch link {
        case .new(let title), .open(let title):
            try require(!title.isEmpty && title.unicodeScalars.count <= BoardLink.titleLimit, "a bad title: \(title)")
            try require(!title.contains("\n"), "a title of several lines")
        case .note(let note):
            try require(!note.isEmpty && note.unicodeScalars.count <= BoardLink.noteLimit, "a bad note")
            let item = Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 200, height: 200), text: note)))
            _ = FileTargets.drawn(Board(title: "", items: [item]))
        }
    }

    private static func webloc(_ address: String) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: ["URL": address], format: .binary, options: 0)
    }

    private static let weblocXML = """
        <?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "">\
        <plist version="1.0"><dict><key>URL</key><string>https://example.com/</string></dict></plist>
        """
}
