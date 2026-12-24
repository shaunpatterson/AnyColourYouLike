import Foundation

/// Where this program is. `Bundle.main` cannot say: it is under the identity borrowed in `scripts/identity.sh`.
enum ThisProgram {
    static let url: URL = {
        var size: UInt32 = 0
        _NSGetExecutablePath(nil, &size)
        var path = [CChar](repeating: 0, count: Int(size))
        _NSGetExecutablePath(&path, &size)
        let bytes = path.prefix { $0 != 0 }.map(UInt8.init(bitPattern:))
        return URL(filePath: String(bytes: bytes, encoding: .utf8) ?? CommandLine.arguments[0])
    }()
}
