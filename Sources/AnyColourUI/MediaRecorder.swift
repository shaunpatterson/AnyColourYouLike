import AVFoundation
import Foundation

/// The microphone, as far as recording a voice note needs it.
@MainActor
protocol VoiceRecorder: AnyObject {
    /// Asks for the microphone if need be; false when the person has refused it.
    func requestPermission() async -> Bool
    func start(writingTo url: URL) throws
    /// Finishes the file begun by `start`.
    func stop()
}

final class Microphone: VoiceRecorder {
    private var recorder: AVAudioRecorder?

    func requestPermission() async -> Bool { await AVAudioApplication.requestRecordPermission() }

    func start(writingTo url: URL) throws {
        #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
        #endif
        let made = try AVAudioRecorder(
            url: url,
            settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ])
        guard made.record() else { throw CocoaError(.fileWriteUnknown) }
        recorder = made
    }

    func stop() {
        recorder?.stop()
        recorder = nil
        #if os(iOS)
            // Lets music that was interrupted carry on.
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}

enum Speaker {
    /// On iPad, makes playback heard even with the ring switch off.
    static func prepare() {
        #if os(iOS)
            try? AVAudioSession.sharedInstance().setCategory(.playback)
        #endif
    }
}
