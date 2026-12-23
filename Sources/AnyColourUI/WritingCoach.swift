import AnyColourCanvas
import AnyColourCore
import Foundation
import Observation

/// Reads the owner's handwriting, and gets better at it from samples. Everything stays on the device.
@MainActor
@Observable
final class WritingCoach {
    private(set) var profile = WritingProfile()
    private(set) var reader = WritingReader(WritingProfile())
    /// The last failure to keep the samples, in words for the person writing.
    private(set) var problem: String?
    /// Called when readings made earlier may be out of date.
    @ObservationIgnored var onLearning: () -> Void = {}
    /// The recogniser underneath. Replaced in tests.
    @ObservationIgnored var recognize: @MainActor ([Stroke], [String]) async throws -> [WrittenLine] = {
        try await Handwriting.read($0, vocabulary: $1)
    }

    private let url: URL
    @ObservationIgnored private var loading: Task<Void, Never>?
    /// Set if the saved samples could not be read, so that they are not written over.
    @ObservationIgnored private var unreadable = false

    init(url: URL) { self.url = url }

    /// Loads the samples the first time they are needed.
    func load() async {
        if loading == nil {
            loading = Task {
                let found = await Task.detached { [url] in Self.read(url) }.value
                switch found {
                case .success(let saved): if let saved { (profile, reader) = saved }
                case .failure:
                    unreadable = true
                    problem = "Your handwriting samples could not be opened, so new ones will not be kept."
                }
            }
        }
        await loading?.value
    }

    /// The recogniser's own reading of each line, to be corrected by `reader`.
    func lines(_ strokes: [Stroke]) async throws -> [WrittenLine] {
        await load()
        return try await recognize(strokes, profile.vocabulary)
    }

    /// What the ink says, a line of text per line of writing.
    func text(_ strokes: [Stroke]) async throws -> String {
        let found = try await lines(strokes)
        return await Task.detached { [reader] in found.map(reader.text).joined(separator: "\n") }.value
    }

    /// Keeps `line` as a sample. `false` if its words could not be told apart.
    func learn(_ line: WrittenLine, says text: String) -> Bool { profile.learn(line, says: text) > 0 }

    func record(_ score: WritingScore) { profile.record(score) }

    /// Puts what was learnt to use, and saves it.
    func finish() async {
        // Closing the gym straight away must not save an empty profile over one still being read.
        await load()
        let work = Task.detached { [profile, url, unreadable] in
            let saved = unreadable || (try? profile.save(to: url)) != nil
            return (reader: WritingReader(profile), saved: saved)
        }
        let result = await work.value
        reader = result.reader
        if !result.saved { problem = "Your handwriting samples could not be saved." }
        onLearning()
    }

    nonisolated private static func read(_ url: URL) -> Result<(WritingProfile, WritingReader)?, any Error> {
        guard FileManager.default.fileExists(atPath: url.path) else { return .success(nil) }
        return Result {
            let saved = try WritingProfile(contentsOf: url)
            return (saved, WritingReader(saved))
        }
    }

    /// Deletes every sample and score.
    func forgetEverything() async {
        await load()
        do {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            (profile, reader, unreadable, problem) = (WritingProfile(), WritingReader(WritingProfile()), false, nil)
            onLearning()
        } catch {
            problem = "Your handwriting samples could not be deleted."
        }
    }
}
