import Foundation

/// The small files beside the boards that hold how a person likes to work: pens, styles and the like.
public enum KeptFile {
    /// `nil` if there is no such file or it is damaged. It counts as damaged too if what is drawn with it could not be
    /// saved.
    public static func read<T: Decodable>(_ type: T.Type, at url: URL) -> T? {
        (try? Data(contentsOf: url)).flatMap { read(type, from: $0) }
    }

    package static func read<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        BoardStore.isBounded(data) ? try? JSONDecoder().decode(type, from: data) : nil
    }
}
