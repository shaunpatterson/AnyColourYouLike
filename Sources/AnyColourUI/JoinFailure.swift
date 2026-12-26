import Foundation
import Network
import Security

/// Why a shared board could not be joined, as far as can be told from outside.
enum JoinFailure: Equatable {
    case wrongCode, notShared, notABoard, hungUp, noSuchName, noAnswer, notAllowed, turnedAway, cutOff

    /// `nil` for trouble that may pass by itself, such as a network that is only just coming up, or the system asking
    /// whether the app may use it.
    init?(_ error: NWError) {
        switch error {
        case .tls(errSSLPeerBadRecordMac): self = .wrongCode
        case .tls: self = .notABoard
        case .posix(.ECONNREFUSED): self = .notShared
        case .posix(.ECONNRESET), .posix(.ECONNABORTED): self = .hungUp
        case .dns(DNSServiceErrorType(kDNSServiceErr_NoSuchRecord)),
            .dns(DNSServiceErrorType(kDNSServiceErr_NoSuchName)):
            self = .noSuchName
        default: return nil
        }
    }

    var words: String { "Could not join. " + reason }

    private var reason: String {
        switch self {
        case .wrongCode: "The code is wrong. Each time a board is shared it gets a new one."
        case .notShared:
            "No board is shared there. Sharing may have stopped, or the address may be a different one now."
        case .notABoard: "Something answers there, but it is not a shared board. Check the address."
        case .hungUp: "Something answers there but hangs up. Check the address, or try again in a moment."
        case .noSuchName: "No device with that name was found."
        case .noAnswer:
            "Nothing answers there. Check the address, and that both devices are on the same network. "
                + "Some networks keep devices apart."
        case .notAllowed: "This app is not allowed to use the local network. Turn that on in Settings, under Privacy."
        case .turnedAway:
            "The code is right, but the other device hung up. It may have a different version of this app, or as many "
                + "people as it can take."
        case .cutOff: "The connection was lost before the whole board was here. Try again."
        }
    }
}
