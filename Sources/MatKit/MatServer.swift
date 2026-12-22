import Foundation

/// The address of a Mat app as a person types it ("photo.example.com", "http://10.0.0.5:4830/"), made an absolute base address without a slash at the end.
public enum MatServer {
    /// Nil when the text is no address of a server (empty, another scheme, no host). Without a scheme it is https. What a browser adds to an address
    /// (`?returnUrl=…`, `#…`) goes; its path stays – a server may live below one – and `reach` tries without it. The host in small letters: "Do.example.com" is
    /// no second server.
    public static func normalize(_ text: String) -> URL? {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // first of all: the query of a sign-in page holds an address itself (`do.example.com/Login?ReturnUrl=https://…`)
        if let end = value.firstIndex(where: { $0 == "?" || $0 == "#" }) {
            value = String(value[..<end])
        }

        guard !value.isEmpty, !value.contains(" ") else {
            return nil
        }

        if !value.contains("://") {
            value = "https://" + value
        }

        while value.hasSuffix("/") {
            value.removeLast()
        }

        guard let url = URL(string: value), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }

        parts.scheme = scheme
        parts.encodedHost = parts.encodedHost?.lowercased()
        return parts.url ?? url
    }

    /// The same server: capital letters in the host, the usual port and a slash at the end make no other one of it (an address kept by an older version has them).
    public static func same(_ a: URL, _ b: URL) -> Bool {
        func key(_ url: URL) -> [String] {
            let scheme = url.scheme?.lowercased() ?? ""
            let port = url.port ?? (scheme == "http" ? 80 : 443)
            var path = url.path()
            while path.hasSuffix("/") { path.removeLast() }
            return [scheme, url.host()?.lowercased() ?? "", String(port), path]
        }

        return a == b || key(a) == key(b)
    }

    /// The first request while connecting: calls `attempt` at the address as typed; where something else answers and the address has a path (copied from the
    /// browser: `/Login`), once more at its root. What it returns comes with the address that worked. Without success it is the error of the address as typed;
    /// cancelled it is always `CancellationError`.
    public static func reach<Answer: Sendable>(_ server: URL, _ attempt: @Sendable (URL) async throws -> Answer) async throws -> (server: URL, answer: Answer) {
        try await reach(server, sleep: { try await Task.sleep(nanoseconds: $0) }, attempt)
    }

    static func reach<Answer: Sendable>(_ server: URL, sleep: (UInt64) async throws -> Void,
                                        _ attempt: @Sendable (URL) async throws -> Answer) async throws -> (server: URL, answer: Answer) {
        do {
            return (server, try await patiently(server, sleep: sleep, attempt))
        } catch {
            if error.isMatCancelled { throw CancellationError() }
            // there is no key yet, so a 401 never means "signed out": MatDo, MatPhoto, TapSale and MatCloud give it for every path they do not know, a proxy for its own
            // password. And a 404 is never about the sign-in, also when the server says it in its own words, as Matmon does for a path it does not know.
            let problem = MatProblem(error), isUnknownPath = problem != .otherService && (error as? MatAPIError)?.status == 404
            let failure: Error = problem == .signedOut || isUnknownPath ? MatProblem.otherService : error
            guard MatProblem(failure) == .otherService, var parts = URLComponents(url: server, resolvingAgainstBaseURL: false), !parts.path.isEmpty else { throw failure }
            parts.path = ""
            guard let root = parts.url else { throw failure }
            do {
                return (root, try await attempt(root))
            } catch let second where second.isMatCancelled {
                throw CancellationError()
            } catch {}
            throw failure
        }
    }

    /// iOS asks the person whether the app may use the local network when it does so for the first time, and refuses the request ("not connected") while it asks (Apple,
    /// TN3179): in the own network once more every two seconds, five times at most.
    private static func patiently<Answer: Sendable>(_ server: URL, sleep: (UInt64) async throws -> Void,
                                                    _ attempt: @Sendable (URL) async throws -> Answer) async throws -> Answer {
        var left = isInOwnNetwork(server) ? 5 : 0
        while true {
            do {
                return try await attempt(server)
            } catch let error as URLError where error.code == .notConnectedToInternet && left > 0 {
                left -= 1
                try await sleep(2_000_000_000)
            }
        }
    }

    /// The same address with http://, when it lies in the own network and iOS allows it there (`NSAllowsLocalNetworking`: an IP address, a name without a dot or one
    /// of .local); nil elsewhere. To OFFER after `MatProblem.noEncryption`, never to take in silence: the key of the device goes over the network as it is.
    public static func withoutEncryption(_ url: URL) -> URL? {
        guard url.scheme?.lowercased() == "https", let host = url.host(percentEncoded: false)?.lowercased(), allowsPlainHTTP(host),
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }

        parts.scheme = "http"
        return parts.url
    }

    /// A page the app may open in its browser: http or https with a host. Nil for anything else – `SFSafariViewController` ends the app at another scheme.
    public static func webPage(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)), ["https", "http"].contains(url.scheme?.lowercased() ?? ""), !(url.host ?? "").isEmpty else {
            return nil
        }

        return url
    }

    /// The server lies in the own network, as far as its address tells: iOS asks the person there whether the app may use the local network, and a no looks like a
    /// server that does not answer – so the sentence for `unreachable` names that switch there.
    public static func isInOwnNetwork(_ url: URL) -> Bool {
        guard let host = url.host(percentEncoded: false)?.lowercased() else { return false }
        return allowsPlainHTTP(host) || [".lan", ".home", ".internal", ".localdomain", ".home.arpa", ".fritz.box"].contains { host.hasSuffix($0) }
    }

    /// Where iOS allows http in the own network (`NSAllowsLocalNetworking`).
    private static func allowsPlainHTTP(_ host: String) -> Bool {
        let host = host.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if host.contains(":") {
            // IPv6: this device, the link, the addresses of one's own (fc00::/7)
            return host == "::1" || ["fe8", "fe9", "fea", "feb", "fc", "fd"].contains { host.hasPrefix($0) }
        }

        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { UInt8($0) }
        guard parts.count == 4, numbers.count == 4 else {
            return !host.contains(".") || host.hasSuffix(".local")
        }

        switch (numbers[0], numbers[1]) {
        case (10, _), (127, _), (192, 168), (169, 254), (172, 16...31), (100, 64...127): return true
        default: return false
        }
    }

    /// The address as it is shown (without https://).
    public static func display(_ url: URL) -> String {
        let text = url.absoluteString
        return text.hasPrefix("https://") ? String(text.dropFirst("https://".count)) : text
    }
}
