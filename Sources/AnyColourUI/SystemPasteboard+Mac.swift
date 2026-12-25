#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import UniformTypeIdentifiers

    /// The Mac pasteboard, also used to read what is dragged in.
    struct GeneralPasteboard: SystemPasteboard {
        private static let boardItems = NSPasteboard.PasteboardType(Incoming.boardItemsType)
        private static let ink = NSPasteboard.PasteboardType(Stroke.pasteboardType)
        private static let pictureTypes = [UTType.png, .jpeg, .heic, .gif]
            .map { NSPasteboard.PasteboardType($0.identifier) }
        static var dragTypes: [NSPasteboard.PasteboardType] {
            [.fileURL, .URL, .string, .tiff, .pdf, ink] + pictureTypes
                + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }
        }

        var board = NSPasteboard.general

        var holdsBoardItems: Bool { board.types?.contains(Self.boardItems) == true }

        func contents() -> [Incoming] { Self.read(board) }

        /// A file has its name as words.
        var mayHoldWords: Bool { board.availableType(from: [.string, .fileURL]) != nil }

        func words() -> String? {
            let items = (board.pasteboardItems ?? []).prefix(Incoming.itemLimit)
            if items.contains(where: { $0.types.contains(.fileURL) }) { return nil }
            let words = items.compactMap { $0.string(forType: .string) }
            return words.isEmpty ? nil : words.joined(separator: "\n")
        }

        func claimForBoardItems(text: String) {
            board.clearContents()
            board.setData(Data([1]), forType: Self.boardItems)
            if !text.isEmpty { board.setString(text, forType: .string) }
        }

        func write(png: Data) {
            board.clearContents()
            board.setData(png, forType: .png)
        }

        func write(text: String) {
            board.clearContents()
            board.setString(text, forType: .string)
        }

        static func read(_ board: NSPasteboard) -> [Incoming] {
            (board.pasteboardItems ?? []).prefix(Incoming.itemLimit).compactMap(incoming)
        }

        private static func incoming(_ item: NSPasteboardItem) -> Incoming? {
            // A copied file also offers its name and icon; only the file itself is wanted.
            if let path = item.string(forType: .fileURL), let url = URL(string: path) { return .file(at: url) }
            func bytes(_ type: NSPasteboard.PasteboardType) -> Data? {
                item.data(forType: type).flatMap { $0.count <= Incoming.byteLimit ? $0 : nil }
            }
            let image =
                pictureTypes.lazy.compactMap(bytes).first
                ?? bytes(.tiff).flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
            return .of(
                ink: bytes(ink), image: image, pdf: bytes(.pdf),
                url: item.string(forType: .URL).flatMap { URL(string: $0) },
                text: item.string(forType: .string))
        }

        /// Sends an editing command to the text field holding the cursor, if there is one.
        static func sendToTextField(_ command: EditCommand) -> Bool {
            guard NSApp?.keyWindow?.firstResponder is NSText else { return false }
            let action =
                switch command {
                case .cut: #selector(NSText.cut(_:))
                case .copy: #selector(NSText.copy(_:))
                case .paste: #selector(NSText.paste(_:))
                }
            return NSApp.sendAction(action, to: nil, from: nil)
        }
    }

    extension AppModel {
        /// Takes a drag from another app, dropped at `point` in board coordinates.
        func accept(drag board: NSPasteboard, at point: Point) -> Bool {
            let contents = GeneralPasteboard.read(board)
            let promises =
                board.readObjects(forClasses: [NSFilePromiseReceiver.self])?
                .compactMap { $0 as? NSFilePromiseReceiver } ?? []
            // Mail and Photos promise a file, and offer only words about it up front.
            let onlyWords = contents.allSatisfy { if case .text = $0 { true } else { false } }
            if onlyWords, !promises.isEmpty {
                for promise in promises.prefix(Incoming.itemLimit) { receive(promise, at: point) }
                return true
            }
            guard !contents.isEmpty else { return false }
            Task { await take(dropped: contents, at: point) }
            return true
        }

        private func receive(_ promise: NSFilePromiseReceiver, at point: Point) {
            guard let folder = try? scratch.makeFolder() else {
                self.error = "Could not receive that file."
                return
            }
            promise.receivePromisedFiles(atDestination: folder, operationQueue: .main) { [weak self] url, failure in
                Task { @MainActor in
                    let file = failure == nil ? Incoming.file(at: url) : nil
                    await self?.take(dropped: file.map { [$0] } ?? [], at: point)
                    try? FileManager.default.removeItem(at: folder)
                }
            }
        }
    }
#endif
