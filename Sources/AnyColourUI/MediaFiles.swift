import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// What a file card can be played as, going by its name.
enum MediaKind {
    case audio, video

    init?(fileName: String) {
        guard let type = UTType(filenameExtension: URL(filePath: fileName).pathExtension) else { return nil }
        if type.conforms(to: .movie) {
            self = .video
        } else if type.conforms(to: .audio) {
            self = .audio
        } else {
            return nil
        }
    }
}

/// A voice note or video that has been opened.
struct MediaClip: Identifiable {
    enum Source {
        case audio(AVAudioPlayer)
        case video(URL)
    }

    /// The card it was opened from.
    let id: UUID
    let name: String
    let source: Source
}

enum MediaFiles {
    /// Longest side of a poster frame, in pixels.
    private static let posterSide = 960.0

    /// The first frame of a video, the right way up; `nil` when `data` is not a video that can be read.
    static func poster(of data: Data, named name: String, in scratch: Scratch) async -> CGImage? {
        // AVFoundation tells the container from the extension, so it needs a file that has one.
        guard let folder = try? scratch.makeFolder() else { return nil }
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "poster").appendingPathExtension(URL(filePath: name).pathExtension)
        guard (try? data.write(to: url, options: .atomic)) != nil else { return nil }
        return await poster(at: url)
    }

    static func poster(at url: URL) async -> CGImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: posterSide, height: posterSide)
        return try? await generator.image(at: .zero).image
    }

    /// What a browser calls the sound or video in a file with this name; `nil` for anything else.
    static func webType(of name: String) -> String? {
        // Voice notes have no extension, and are recorded so.
        if isVoiceNote(name) { return "audio/mp4" }
        guard MediaKind(fileName: name) != nil else { return nil }
        return UTType(filenameExtension: URL(filePath: name).pathExtension)?.preferredMIMEType
    }

    static func player(for data: Data) -> AVAudioPlayer? { try? AVAudioPlayer(data: data) }

    /// How long a recording lasts; `nil` when there is no sound in `data`.
    static func seconds(of data: Data) -> TimeInterval? {
        player(for: data).flatMap { $0.duration > 0 ? $0.duration : nil }
    }

    static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    /// Minutes and seconds, such as `1:05`.
    static func clock(_ seconds: TimeInterval) -> String {
        let whole = seconds.isFinite ? Int(min(max(seconds, 0), 359_999).rounded()) : 0
        return "\(whole / 60):\(whole % 60 < 10 ? "0" : "")\(whole % 60)"
    }

    private static let voiceNote = "Voice note "

    static func voiceNoteName(_ seconds: TimeInterval) -> String { voiceNote + clock(seconds) }

    static func isVoiceNote(_ name: String) -> Bool { name.hasPrefix(voiceNote) }
}
