import Foundation

/// How far a long piece of work has come, from 0 to 1. Called from any thread.
public typealias ProgressReport = @Sendable (Double) -> Void

/// Why files could not be written, in words for the person.
public enum WriteError: Error, Equatable, LocalizedError {
    case full, notAllowed, unavailable
    /// It is there, but on the other side of a network.
    case offline
    /// What was read back is not what was written.
    case unreliable
    case other(String)

    /// By the domain of the error.
    private static let codes: [String: [Int: Self]] = [
        NSPOSIXErrorDomain: known([
            (.full, [ENOSPC, EDQUOT]), (.notAllowed, [EACCES, EPERM, EROFS]),
            (.unavailable, [ENOENT, ENXIO, ENODEV, ETIMEDOUT, ENOTCONN, ESTALE]),
            (.offline, [ENETDOWN, ENETUNREACH, EHOSTDOWN, EHOSTUNREACH]),
        ]),
        NSCocoaErrorDomain: known([
            (.full, [NSFileWriteOutOfSpaceError, NSUbiquitousFileNotUploadedDueToQuotaError]),
            (.notAllowed, [NSFileWriteNoPermissionError, NSFileWriteVolumeReadOnlyError]),
            (.unavailable, [NSFileNoSuchFileError, NSFileReadNoSuchFileError]),
            // The last is what is left of waiting for a file that a service did not bring in time.
            (
                .offline,
                [NSUbiquitousFileUbiquityServerNotAvailable, NSUbiquitousFileUnavailableError, NSUserCancelledError]
            ),
        ]),
        NSURLErrorDomain: known([
            (
                .offline,
                [
                    NSURLErrorNotConnectedToInternet, NSURLErrorTimedOut, NSURLErrorCannotConnectToHost,
                    NSURLErrorNetworkConnectionLost,
                ]
            )
        ]),
        // Its framework is not used here: not signed in, no room, and no server.
        "NSFileProviderErrorDomain": [-1_000: .notAllowed, -1_003: .full, -1_004: .offline],
    ]

    private static func known(_ codes: [(Self, [some BinaryInteger])]) -> [Int: Self] {
        Dictionary(codes.flatMap { error, codes in codes.map { (Int($0), error) } }) { first, _ in first }
    }

    public var errorDescription: String? {
        switch self {
        case .full: "There is not enough space."
        case .notAllowed: "Any Colour You Like may not write there. Choose another folder."
        case .unavailable: "The folder is not available. It may have been moved, deleted or disconnected."
        case .offline: "The folder cannot be reached. Check the network connection."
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
            } else {
                found = Self.codes[cause.domain]?[cause.code] ?? found
            }
            next = cause.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        self = found ?? .other(error.localizedDescription)
    }

    static var last: Self { Self(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)) }
}
