import Foundation

/// What went wrong between an app and a server, sorted by what the person can do about it. MatKit has no localisation: the app has one sentence per case, and
/// every app of the family the same one (MatKit README › What went wrong) – never the raw text of the system or of an HTTP status.
public enum MatProblem: Error, Equatable, Sendable {
    /// The app or the person stopped it: nothing to say.
    case cancelled
    /// No network, no such host, nobody answers.
    case unreachable
    /// No secure connection came about: mostly a server without https, as one at home without a certificate. `MatServer.withoutEncryption` is the address to offer.
    case noEncryption
    /// iOS refuses plain http outside of the own network – and inside of it for a name with a dot (nas.fritz.box): only the IP address works there.
    case plainHTTPRefused
    /// The certificate has expired, belongs to another name or comes from nobody the iPhone knows.
    case certificate
    /// Something else answered: a web page, a proxy, a server without the API of the app.
    case otherService
    /// The server has a problem or asks for patience.
    case busy
    /// Too large for the server, or for a proxy in front of it that says no more about it (413).
    case tooLarge
    /// The key of this device is not valid any more: the person connects the app again. While connecting there is no key yet: something in front of the server asks
    /// for a password (as `otherService`).
    case signedOut
    /// The code of the sign-in ran out before the person allowed this device.
    case expired
    /// The person refused this device in the browser.
    case denied
    /// What the server says itself, for people and in the language of the app.
    case refused(String)

    /// Sorts what a request of MatKit threw. An app with an error type of its own makes a `MatAPIError(status:message:)` of it first, or a 401 is not known as one.
    public init(_ error: Error) {
        switch error {
        case let problem as MatProblem:
            self = problem
        case is CancellationError:
            self = .cancelled
        case let error as URLError:
            self = Self.fileTrouble.contains(error.code) ? .refused(error.localizedDescription) : MatProblem(code: error.code)
        case let error as MatAPIError:
            if error.needsSignIn {
                self = .signedOut
            } else if error.status == 400, error.code == "access_denied" {
                self = .denied
            } else if error.status == 400, error.code == "expired_token" {
                self = .expired
            } else if error.hasOwnMessage {
                self = .refused(error.message)
            } else if error.status == 413 {
                self = .tooLarge
            } else {
                self = error.isPassing || error.status >= 500 ? .busy : .otherService
            }
        case is DecodingError:
            self = .otherService
        case is DeviceSignInError:
            self = .expired
        case let error as CloudSignInError:
            self = error == .denied ? .denied : .expired
        default:
            let error = error as NSError
            switch error.domain {
            case NSURLErrorDomain:
                let code = URLError.Code(rawValue: error.code)
                self = Self.fileTrouble.contains(code) ? .refused(error.localizedDescription) : MatProblem(code: code)
            case NSPOSIXErrorDomain where Self.brokenConnection.contains(Int32(truncatingIfNeeded: error.code)), "kCFErrorDomainCFNetwork":
                self = .unreachable
            default:
                self = .refused(error.localizedDescription)
            }
        }
    }

    /// A connection that broke below URLSession – above all the one iOS took while the app was suspended (53, "Software caused connection abort").
    private static let brokenConnection: Set<Int32> = [ENETDOWN, ENETUNREACH, ENETRESET, ECONNABORTED, ECONNRESET, ENOTCONN, ETIMEDOUT, ECONNREFUSED, EHOSTDOWN, EHOSTUNREACH,
                                                       EPIPE, EPROTO, ENODATA]

    /// A file of the device URLSession could not read or write while it sent or loaded – a full disk is no server that cannot be reached.
    private static let fileTrouble: Set<URLError.Code> = [.cannotCreateFile, .cannotOpenFile, .cannotCloseFile, .cannotWriteToFile, .cannotRemoveFile, .cannotMoveFile,
                                                          .fileDoesNotExist, .fileIsDirectory, .noPermissionsToReadFile, .dataLengthExceedsMaximum]

    init(code: URLError.Code) {
        switch code {
        case .cancelled, .userCancelledAuthentication:
            self = .cancelled
        case .secureConnectionFailed:
            self = .noEncryption
        case .appTransportSecurityRequiresSecureConnection:
            self = .plainHTTPRefused
        case .serverCertificateHasBadDate, .serverCertificateUntrusted, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected, .clientCertificateRequired:
            self = .certificate
        case .badServerResponse, .cannotParseResponse, .cannotDecodeContentData, .cannotDecodeRawData, .downloadDecodingFailedMidStream,
             .downloadDecodingFailedToComplete, .zeroByteResource, .httpTooManyRedirects, .redirectToNonExistentLocation:
            self = .otherService
        default:
            self = .unreachable
        }
    }
}

public extension Error {
    /// The app or the person stopped it (`CancellationError`, a cancelled request): a page that goes away stops its loading – that is no error to show.
    var isMatCancelled: Bool { MatProblem(self) == .cancelled }
}
