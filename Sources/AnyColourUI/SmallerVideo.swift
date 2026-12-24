import AVFoundation
import Foundation

/// Makes a video on a board no larger than 1080p.
struct SmallerVideo {
    /// The longest and shortest sides of 1080p.
    private static let sides = (long: 1_920.0, short: 1_080.0)
    /// How far off the system's guess at the size of the result can be. It was within 1% when tried on noise.
    private static let leeway = 1.1
    /// Seconds by which two copies of one video may differ in length.
    private static let slack = 0.5
    private static let types: [String: AVFileType] = ["mov": .mov, "qt": .mov, "mp4": .mp4, "m4v": .m4v]

    /// Keeps the colors of HDR video, and never makes a smaller video larger.
    private static let preset = AVAssetExportPresetHEVC1920x1080

    private let asset: AVURLAsset
    private let type: AVFileType

    /// `nil` for one that is small enough already, or would lose more than detail.
    init?(at url: URL) async {
        // What it is called stays the same, so what is in it has to as well.
        guard let kind = Self.types[url.pathExtension.lowercased()] else { return nil }
        (type, asset) = (kind, AVURLAsset(url: url))
        guard let tracks = try? await asset.loadTracks(withMediaType: .video), !tracks.isEmpty else { return nil }
        var isLarge = false
        for track in tracks {
            guard let (frame, traits) = try? await track.load(.naturalSize, .mediaCharacteristics),
                Set(traits).isDisjoint(with: [.containsAlphaChannel, .containsStereoMultiviewVideo])
            else { return nil }
            if max(frame.width, frame.height) > Self.sides.long || min(frame.width, frame.height) > Self.sides.short {
                isLarge = true
            }
        }
        if !isLarge { return nil }
    }

    /// The name of a file that holds what `names` are given to; `nil` when they do not agree on what it is.
    static func fileName(for names: [String]) -> String? {
        let endings = Set(names.map { URL(filePath: $0).pathExtension.lowercased() })
        guard endings.count == 1, let ending = endings.first, types[ending] != nil else { return nil }
        return "video.\(ending)"
    }

    /// At most how many bytes it will take.
    func expectedSize() async -> Int? {
        guard let session = AVAssetExportSession(asset: asset, presetName: Self.preset),
            let guess = try? await session.estimatedOutputFileLengthInBytes, guess > 0
        else { return nil }
        return Int(Double(guess) * Self.leeway)
    }

    /// Writes the smaller video to `url`. Returns whether it is all there.
    func export(to url: URL, progress: @escaping @Sendable (Double) -> Void) async throws -> Bool {
        guard let session = AVAssetExportSession(asset: asset, presetName: Self.preset) else { return false }
        let states = session.states(updateInterval: 0.2)
        let watching = Task {
            for await state in states {
                if case .exporting(let done) = state { progress(done.fractionCompleted) }
            }
        }
        defer { watching.cancel() }
        try await session.export(to: url, as: type)
        let made = AVURLAsset(url: url)
        let (old, new) = (try await asset.load(.duration).seconds, try await made.load(.duration).seconds)
        let sounds = (
            try await asset.loadTracks(withMediaType: .audio), try await made.loadTracks(withMediaType: .audio)
        )
        return sounds.0.isEmpty == sounds.1.isEmpty && abs(old - new) < Self.slack
    }
}
