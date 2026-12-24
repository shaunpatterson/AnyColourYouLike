import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// The voice note being recorded.
struct VoiceRecording {
    let url: URL
    let started: Date
}

extension AppModel {
    // MARK: Voice notes

    func startRecording() async {
        guard let editor, recording == nil else { return }
        stopPlayback()
        guard await recorder.requestPermission() else {
            error = "Any Colour You Like may not use the microphone. Allow it in Settings to record audio."
            return
        }
        // Permission can take as long as the person does: the board may have changed meanwhile.
        guard self.editor === editor, recording == nil else { return }
        do {
            let url = try scratch.makeFolder().appending(path: "voice.m4a")
            try recorder.start(writingTo: url)
            recording = VoiceRecording(url: url, started: Date())
        } catch {
            recorder.stop()
            self.error = "Could not start recording."
        }
    }

    /// Stops recording and puts the voice note in the middle of the view.
    func finishRecording() async {
        guard let note = recording, let editor else { return }
        recording = nil
        recorder.stop()
        defer { try? FileManager.default.removeItem(at: note.url) }
        guard let data = try? Data(contentsOf: note.url), let seconds = MediaFiles.seconds(of: data) else {
            error = "Nothing was recorded."
            return
        }
        await attempt {
            let asset = try await library.store(for: editor.board.id).addAsset(data)
            let frame = centred(width: 260, height: 56)
            editor.insert(.file(FileCard(frame: frame, asset: asset, name: MediaFiles.voiceNoteName(seconds))))
        }
        controller?.tool = .select
    }

    func cancelRecording() {
        guard let note = recording else { return }
        recording = nil
        recorder.stop()
        try? FileManager.default.removeItem(at: note.url)
    }

    // MARK: Video

    /// Places a video in the middle of the view as a card showing its first frame.
    func insertVideo(_ data: Data, named name: String) async {
        guard let editor else { return }
        await attempt {
            guard let card = try await videoCard(data, named: name, board: editor.board.id) else {
                error = "That file is not a video."
                return
            }
            guard self.editor === editor else { return }
            editor.insert(card)
        }
        controller?.tool = .select
    }

    /// The card for a video kept in `board`, with its poster ready to draw; `nil` when this is not a video.
    func videoCard(_ data: Data, named name: String, board: UUID) async throws -> Item.Content? {
        guard MediaKind(fileName: name) == .video,
            let poster = await MediaFiles.poster(of: data, named: name, in: scratch)
        else { return nil }
        let asset = try await library.store(for: board).addAsset(data)
        images[asset] = poster
        let (width, height) = (Double(poster.width), Double(poster.height))
        let scale = min(1, 480 / max(width, height))
        return .file(FileCard(frame: centred(width: width * scale, height: height * scale), asset: asset, name: name))
    }

    // MARK: Posters

    /// Videos on the open board still without a poster, such as ones arriving from a shared board.
    var missingPosters: [String] {
        editor?.board.items.compactMap { item in
            guard case .file(let card) = item.content, images[card.asset] == nil,
                MediaKind(fileName: card.name) == .video
            else { return nil }
            return card.asset
        } ?? []
    }

    func loadPosters() async {
        guard let editor, !missingPosters.isEmpty else { return }
        let store = await library.store(for: editor.board.id)
        let made = await posters(for: editor.board, in: store)
        guard self.editor === editor else { return }
        images.merge(made)
    }

    /// A poster frame for each video card of `board` whose bytes can be read.
    func posters(for board: Board, in store: BoardStore) async -> [String: CGImage] {
        var made: [String: CGImage] = [:]
        for case .file(let card) in board.items.map(\.content) where MediaKind(fileName: card.name) == .video {
            if let known = images[card.asset] {
                made[card.asset] = known
            } else if let data = try? await store.asset(card.asset) {
                made[card.asset] = await MediaFiles.poster(of: data, named: card.name, in: scratch)
            }
        }
        return made
    }

    /// Posters as PNG files, for formats that embed pictures and cannot show a video.
    func posterFiles(for board: Board) -> [String: Data] {
        var files: [String: Data] = [:]
        for case .file(let card) in board.items.map(\.content) {
            files[card.asset] = images[card.asset].flatMap(MediaFiles.png)
        }
        return files
    }

    // MARK: Playback

    /// What plays a file card in the app; `nil` for files to preview instead.
    func mediaClip(for card: FileCard, item: UUID) async -> MediaClip? {
        let kind = MediaKind(fileName: card.name)
        if kind == .video, images[card.asset] != nil {
            guard let url = await previewURL(for: card) else { return nil }
            return MediaClip(id: item, name: card.name, source: .video(url))
        }
        // Voice notes are named without an extension, so those are tried too.
        guard kind != nil || URL(filePath: card.name).pathExtension.isEmpty, let board = editor?.board.id,
            let data = try? await library.store(for: board).asset(card.asset),
            let player = MediaFiles.player(for: data)
        else { return nil }
        return MediaClip(id: item, name: card.name, source: .audio(player))
    }
}
