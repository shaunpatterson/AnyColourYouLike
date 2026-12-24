import Foundation

/// How far a long piece of work has come, from 0 to 1. Called from any thread.
public typealias ProgressReport = @Sendable (Double) -> Void

/// Why files could not be written, in words for the person.
public enum WriteError: Error, Equatable, LocalizedError {
    case full, notAllowed, unavailable
    /// What was read back is not what was written.
    case unreliable
    case other(String)

    private static let codes: [POSIXErrorCode: Self] = [
        .ENOSPC: .full, .EDQUOT: .full, .EACCES: .notAllowed, .EPERM: .notAllowed, .EROFS: .notAllowed,
        .ENOENT: .unavailable, .ENXIO: .unavailable, .ENODEV: .unavailable, .ETIMEDOUT: .unavailable,
        .ENOTCONN: .unavailable, .ESTALE: .unavailable,
    ]
    private static let cocoaCodes: [CocoaError.Code: Self] = [
        .fileWriteOutOfSpace: .full, .fileWriteNoPermission: .notAllowed, .fileWriteVolumeReadOnly: .notAllowed,
        .fileNoSuchFile: .unavailable, .fileReadNoSuchFile: .unavailable,
    ]

    public var errorDescription: String? {
        switch self {
        case .full: "There is not enough space."
        case .notAllowed: "Any Colour You Like may not write there. Choose another folder."
        case .unavailable: "The folder is not available. It may have been moved, deleted or disconnected."
        case .unreliable: "What was written there could not be read back. The disk may be failing."
        case .other(let words): words
        }
    }

    /// The system wraps errors in others; the innermost cause that is known says the most.
    public init(_ error: any Error) {
        var next: NSError? = error as NSError
        var found: Self?
        while let cause = next {
            if let known = cause as? Self {
                found = known
            } else if cause.domain == NSPOSIXErrorDomain, let code = POSIXErrorCode(rawValue: Int32(cause.code)) {
                found = Self.codes[code] ?? found
            } else if cause.domain == NSCocoaErrorDomain {
                found = Self.cocoaCodes[CocoaError.Code(rawValue: cause.code)] ?? found
            }
            next = cause.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        self = found ?? .other(error.localizedDescription)
    }

    static var last: Self { Self(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)) }
}
