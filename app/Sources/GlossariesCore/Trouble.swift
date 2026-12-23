import Foundation

/// Why our glossaries did not arrive.
public enum Trouble: Error, Equatable, Sendable {
    case offline
    /// Too slow, too busy, or not what it should be.
    case noAnswer
    case diskFull
    /// This app may not write there, or the disk is gone.
    case noAccess

    public init(_ error: Error) {
        let cause = (error as NSError).underlyingErrors.first ?? error
        self = switch error {
        case let trouble as Trouble: trouble
        case let error as URLError: Self.withoutInternet.contains(error.code) ? .offline : .noAnswer
        case CocoaError.fileWriteOutOfSpace: .diskFull
        case _ where Self.isFull(cause as NSError): .diskFull
        default: .noAccess
        }
    }

    private static let withoutInternet: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .dnsLookupFailed, .dataNotAllowed, .internationalRoamingOff,
    ]

    private static func isFull(_ error: NSError) -> Bool {
        error.domain == NSPOSIXErrorDomain && [ENOSPC, EDQUOT].contains(Int32(error.code))
    }
}
