import Foundation

/// What a device gets when it starts its sign-in: the secret code it polls with, the code the person sees and the page where they allow it.
public struct DeviceStart: Decodable, Equatable, Sendable {
    public let deviceCode: String
    public let userCode: String
    public let verificationUrl: String
    public let interval: Int
    public let expiresIn: Int

    public init(deviceCode: String, userCode: String, verificationUrl: String, interval: Int, expiresIn: Int) {
        self.deviceCode = deviceCode
        self.userCode = userCode
        self.verificationUrl = verificationUrl
        self.interval = interval
        self.expiresIn = expiresIn
    }
}

public extension DeviceStart {
    /// The page to open (`MatSignInPage`); nil when the server named none a browser can open – its public address lacks the https:// then.
    var page: URL? { MatServer.webPage(verificationUrl) }
}

/// The token a device gets once the person allowed it.
public struct DeviceToken: Decodable, Equatable, Sendable {
    public let token: String
    public let accountName: String?
}

/// The sign-in of a device of the Mat apps (RFC 8628 in short, MatPhoto's `device/start` and `device/poll`): no password in the app – the person opens the
/// page, signs in there as always (also through MatIdentity) and allows the device; the device polls until it gets its token.
public enum DeviceSignIn {
    struct StartBody: Encodable {
        let client: String
        let deviceName: String
    }

    struct PollBody: Encodable {
        let deviceCode: String
    }

    public static func start(_ client: MatClient, app: String, deviceName: String) async throws -> DeviceStart {
        try await client.post("device/start", body: StartBody(client: app, deviceName: deviceName))
    }

    /// The token once the person allowed it, nil while they have not (428 or 202). Denied or expired: the error of the API (400).
    public static func poll(_ client: MatClient, deviceCode: String) async throws -> DeviceToken? {
        let request = client.request("device/poll", method: "POST", json: try MatClient.encoder.encode(PollBody(deviceCode: deviceCode)))
        let (data, response) = try await client.session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MatAPIError(status: 0, message: "No HTTP answer.")
        }

        switch http.statusCode {
        case 200:
            return try MatClient.decoder.decode(DeviceToken.self, from: data)
        case 202, 428:
            return nil
        default:
            throw MatAPIError.from(status: http.statusCode, data: data)
        }
    }

    /// What a 429 adds to the interval (RFC 8628, `slow_down`), in nanoseconds: two devices behind one address share the server's limit.
    static let slowDown: UInt64 = 5_000_000_000

    /// What a poll that failed adds to the interval – or the error that ends the wait. A busy server and a moment without a network pass, and so does a connection
    /// iOS took from the app while the person was in another one (their mail, their passwords).
    static func pause(after error: Error) throws -> UInt64 {
        if error.isMatCancelled { throw CancellationError() }
        if let error = error as? MatAPIError {
            guard error.isPassing else { throw error }
            return error.status == 429 ? slowDown : 0
        }

        guard error is URLError || MatProblem(error) == .unreachable else { throw error }
        return 0
    }

    /// Polls in the interval of the server until the person allowed the device (the token), denied it or the code expired (an error). A moment without a network
    /// or with a busy server (`MatAPIError.isPassing`) is tried again, after a 429 five seconds slower. Cancelling the task stops it
    /// (always `CancellationError`).
    public static func waitForToken(_ client: MatClient, start: DeviceStart, sleep: (UInt64) async throws -> Void = { try await Task.sleep(nanoseconds: $0) }) async throws -> DeviceToken {
        let deadline = Date().addingTimeInterval(TimeInterval(max(start.expiresIn, 30)))
        var interval = UInt64(min(max(start.interval, 1), 30)) * 1_000_000_000
        while Date() < deadline {
            try await sleep(interval)
            try Task.checkCancellation()
            do {
                if let token = try await poll(client, deviceCode: start.deviceCode) {
                    return token
                }
            } catch {
                interval += try pause(after: error)
            }
        }

        throw DeviceSignInError.expired
    }
}

/// The code ran out before the person allowed the device (the app says it in its language).
public enum DeviceSignInError: Error, Equatable {
    case expired
}
