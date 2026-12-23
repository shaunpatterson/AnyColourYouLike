#if canImport(AppKit)
    import AVFoundation
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// A microphone that "records" a silent file of a chosen length.
    @MainActor
    final class FakeRecorder: VoiceRecorder {
        var allowed = true
        var broken = false
        /// Zero leaves no file at all behind.
        var seconds = 12.0
        private(set) var url: URL?
        private(set) var stops = 0

        func requestPermission() async -> Bool {
            await Task.yield()
            return allowed
        }

        func start(writingTo url: URL) throws {
            if broken { throw CocoaError(.fileWriteUnknown) }
            self.url = url
            if seconds > 0 { try writeSilence(seconds, to: url) }
        }

        func stop() { stops += 1 }
    }

    private func writeSilence(_ seconds: Double, to url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 22_050, AVNumberOfChannelsKey: 1,
        ]
        // Closing, which finishes the file, happens when this goes out of scope.
        let file = try AVAudioFile(forWriting: url, settings: settings)
        let frames = AVAudioFrameCount(seconds * 22_050)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames))
        buffer.frameLength = frames
        try file.write(from: buffer)
    }

    /// A short, solid red movie.
    func redMovie(width: Int, height: Int) async throws -> Data {
        let url = URL.temporaryDirectory.appending(path: "red-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try AVAssetWriter(url: url, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
            ])
        writer.add(input)
        try #require(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &made)
        let buffer = try #require(made)
        CVPixelBufferLockBaseAddress(buffer, [])
        let base = try #require(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<height {
            for x in 0..<width {
                for (channel, value) in [0, 0, 255, 255].enumerated() {
                    base[y * row + x * 4 + channel] = UInt8(value)
                }
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        try #require(adaptor.append(buffer, withPresentationTime: .zero))
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: 1, timescale: 1))
        await writer.finishWriting()
        return try Data(contentsOf: url)
    }

    /// Seconds of sound a clip holds; `nil` when it is not audio.
    func soundLength(_ clip: MediaClip) -> Double? {
        if case .audio(let player) = clip.source { player.duration } else { nil }
    }
#endif
