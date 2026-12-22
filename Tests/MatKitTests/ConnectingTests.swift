import XCTest
@testable import MatKit

/// What the apps say when they connect: the address, what went wrong, the page of the sign-in, the name of the device, the addresses of MatCloud.
final class ConnectingTests: XCTestCase {
    override func setUp() {
        StubProtocol.answers = [:]
        StubProtocol.requests = []
    }

    // MARK: the address

    func testAnAddressCopiedFromTheBrowserIsTaken() {
        XCTAssertEqual(MatServer.normalize("https://do.example.com/Login?returnUrl=%2FToday")?.absoluteString, "https://do.example.com/Login")
        XCTAssertEqual(MatServer.normalize("do.example.com/#/today")?.absoluteString, "https://do.example.com")
        XCTAssertEqual(MatServer.normalize("https://example.com/?a=1")?.absoluteString, "https://example.com")
        XCTAssertNil(MatServer.normalize("https://?a=1"))
        XCTAssertEqual(MatServer.normalize("do.example.com/Login?ReturnUrl=https://do.example.com/Today now")?.absoluteString, "https://do.example.com/Login")
    }

    func testWhereAnotherPageAnswersTheRootIsTried() async throws {
        let typed = URL(string: "https://do.example.com/Login")!
        let found = try await MatServer.reach(typed) { server -> String in
            guard server.path().isEmpty else { throw MatAPIError.from(status: 404, data: Data("<html>".utf8)) }
            return "here"
        }
        XCTAssertEqual(found.server.absoluteString, "https://do.example.com")
        XCTAssertEqual(found.answer, "here")
    }

    /// MatDo, MatPhoto, TapSale and MatCloud answer a path they do not know with 401: no key is there yet, so nobody is "signed out".
    func testA401WhileConnectingIsAnotherPage() async throws {
        let typed = URL(string: "https://do.example.com/Account/Login")!
        let found = try await MatServer.reach(typed) { server -> Int in
            guard server.path().isEmpty else { throw MatAPIError.from(status: 401, data: Data()) }
            return 1
        }
        XCTAssertEqual(found.server.absoluteString, "https://do.example.com")
        for address in [typed, URL(string: "https://do.example.com")!] {
            do {
                _ = try await MatServer.reach(address) { _ -> Int in throw MatAPIError.from(status: 401, data: Data()) }
                XCTFail("nobody let it in")
            } catch {
                XCTAssertEqual(MatProblem(error), .otherService)
            }
        }
    }

    /// Matmon says its own sentence for a path it does not know: the root is tried all the same, and nobody reads that sentence.
    func testA404WithWordsOfItsOwnIsAnotherPageToo() async throws {
        let unknown = MatAPIError.from(status: 404, data: Data(#"{"error":"not_found","message":"No such endpoint."}"#.utf8))
        XCTAssertEqual(MatProblem(unknown), .refused("No such endpoint."))
        let typed = URL(string: "https://monitor.example.com/Dashboard")!
        let found = try await MatServer.reach(typed) { server -> Int in
            guard server.path().isEmpty else { throw unknown }
            return 1
        }
        XCTAssertEqual(found.server.absoluteString, "https://monitor.example.com")
        do {
            _ = try await MatServer.reach(typed) { _ -> Int in throw unknown }
            XCTFail("nobody let it in")
        } catch {
            XCTAssertEqual(MatProblem(error), .otherService)
        }
    }

    /// While iOS asks for the local network it refuses the first request: in the own network it is tried again, elsewhere "offline" is said at once.
    func testTheOwnNetworkIsTriedAgainWhileTheSystemAsks() async throws {
        final class Count: @unchecked Sendable { var asked = 0, slept = 0 }
        let count = Count()
        let found = try await MatServer.reach(URL(string: "http://192.168.1.20:4820")!, sleep: { _ in count.slept += 1 }) { _ -> String in
            count.asked += 1
            guard count.asked > 3 else { throw URLError(.notConnectedToInternet) }
            return "here"
        }
        XCTAssertEqual(found.answer, "here")
        XCTAssertEqual(count.slept, 3)

        for (address, times) in [("http://192.168.1.20:4820", 6), ("https://do.example.com", 1)] {
            let count = Count()
            do {
                _ = try await MatServer.reach(URL(string: address)!, sleep: { _ in count.slept += 1 }) { _ -> Int in
                    count.asked += 1
                    throw URLError(.notConnectedToInternet)
                }
                XCTFail("there is no network")
            } catch {
                XCTAssertEqual(MatProblem(error), .unreachable)
            }
            XCTAssertEqual(count.asked, times, address)
        }
    }

    func testCancelledWhileConnecting() async {
        do {
            _ = try await MatServer.reach(URL(string: "https://do.example.com/Login")!) { _ -> Int in throw URLError(.cancelled) }
            XCTFail("it was cancelled")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
    }

    func testAnAddressThatAnswersIsKept() async throws {
        let typed = URL(string: "https://example.com/paper")!
        let found = try await MatServer.reach(typed) { _ in 1 }
        XCTAssertEqual(found.server, typed)
    }

    /// Without the app at the root either it is the error of the address the person typed; a server that says something itself is not asked twice.
    func testTheFirstErrorCounts() async {
        do {
            _ = try await MatServer.reach(URL(string: "https://example.com/a")!) { server -> Int in
                throw server.path().isEmpty ? MatAPIError(status: 500, message: "Kaputt.") : MatAPIError.from(status: 404, data: Data())
            }
            XCTFail("nothing answered")
        } catch {
            XCTAssertEqual((error as? MatAPIError)?.status, 404)
        }

        do {
            _ = try await MatServer.reach(URL(string: "https://example.com/a")!) { server -> Int in
                XCTAssertFalse(server.path().isEmpty, "the server spoke for itself")
                throw MatAPIError(status: 403, message: "Diese App ist abgeschaltet.")
            }
            XCTFail("it was refused")
        } catch {
            XCTAssertEqual(MatProblem(error), .refused("Diese App ist abgeschaltet."))
        }
    }

    func testPlainHTTPIsOfferedInTheOwnNetworkOnly() {
        func http(_ text: String) -> String? { MatServer.withoutEncryption(URL(string: text)!)?.absoluteString }
        XCTAssertEqual(http("https://192.168.1.20:4820"), "http://192.168.1.20:4820")
        XCTAssertEqual(http("https://10.0.0.5/paper"), "http://10.0.0.5/paper")
        XCTAssertEqual(http("https://172.20.1.1"), "http://172.20.1.1")
        XCTAssertEqual(http("https://nas:4820"), "http://nas:4820")
        XCTAssertEqual(http("https://nas.local"), "http://nas.local")
        XCTAssertEqual(http("https://[fd00::1]:4820"), "http://[fd00::1]:4820")
        XCTAssertNil(http("https://172.32.1.1"))
        XCTAssertNil(http("https://8.8.8.8"))
        XCTAssertNil(http("https://do.example.com"))
        XCTAssertNil(http("https://nas.lan"), "iOS refuses it all the same")
        XCTAssertNil(http("http://192.168.1.20"), "it is without already")
        XCTAssertNil(http("https://1.2.3.4.example.com"))
    }

    /// Where the sentence for a server that does not answer names the switch "Local Network" of iOS – also for the names routers give (http is refused for those).
    func testTheOwnNetworkIsKnownByItsAddress() {
        for name in ["https://192.168.1.20:4820", "http://nas:4820", "https://nas.local", "https://nas.lan", "https://NAS.fritz.box", "https://[fe80::1]"] {
            XCTAssertTrue(MatServer.isInOwnNetwork(URL(string: name)!), name)
        }

        for name in ["https://do.example.com", "https://8.8.8.8", "https://fritz.box.example.com", "https://matcloud.info"] {
            XCTAssertFalse(MatServer.isInOwnNetwork(URL(string: name)!), name)
        }
    }

    // MARK: what went wrong

    func testEveryErrorHasItsKind() {
        func kind(_ code: URLError.Code) -> MatProblem { MatProblem(URLError(code)) }
        XCTAssertEqual(kind(.cancelled), .cancelled)
        XCTAssertEqual(MatProblem(CancellationError()), .cancelled)
        XCTAssertEqual(kind(.notConnectedToInternet), .unreachable)
        XCTAssertEqual(kind(.timedOut), .unreachable)
        XCTAssertEqual(kind(.cannotFindHost), .unreachable)
        XCTAssertEqual(kind(.secureConnectionFailed), .noEncryption)
        XCTAssertEqual(kind(.appTransportSecurityRequiresSecureConnection), .plainHTTPRefused)
        XCTAssertEqual(kind(.serverCertificateUntrusted), .certificate)
        XCTAssertEqual(kind(.serverCertificateHasBadDate), .certificate)
        XCTAssertEqual(kind(.cannotParseResponse), .otherService)
        XCTAssertEqual(MatProblem(NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)), .unreachable)
        XCTAssertEqual(MatProblem(MatAPIError(status: 0, message: "No HTTP answer.")), .otherService)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 401, data: Data())), .signedOut)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 404, data: Data("<html>".utf8))), .otherService)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 500, data: Data())), .busy)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 429, data: Data())), .busy)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 507, data: Data(#"{"message":"Der Speicher ist voll."}"#.utf8))), .refused("Der Speicher ist voll."))
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 404, data: Data(#"{"message":"Not Found"}"#.utf8))), .otherService, "a gateway names the status itself")
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 413, data: Data("<html>".utf8))), .tooLarge)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 413, data: Data(#"{"message":"Höchstens 50 MB."}"#.utf8))), .refused("Höchstens 50 MB."))
        XCTAssertEqual(MatProblem(NSError(domain: NSPOSIXErrorDomain, code: 53)), .unreachable)
        XCTAssertEqual(MatProblem(NSError(domain: NSPOSIXErrorDomain, code: Int(EPIPE))), .unreachable)
        XCTAssertEqual(MatProblem(NSError(domain: "kCFErrorDomainCFNetwork", code: 2)), .unreachable)
        XCTAssertNotEqual(MatProblem(NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))), .unreachable, "a full disk is no network")
        for code in [NSURLErrorCannotWriteToFile, NSURLErrorCannotCreateFile, NSURLErrorNoPermissionsToReadFile] {
            let error = NSError(domain: NSURLErrorDomain, code: code, userInfo: [NSLocalizedDescriptionKey: "Kein Platz mehr."])
            XCTAssertEqual(MatProblem(error), .refused("Kein Platz mehr."), "a file of the device, not the server (\(code))")
            XCTAssertEqual(MatProblem(URLError(_nsError: error)), .refused("Kein Platz mehr."))
        }
        XCTAssertEqual(kind(.downloadDecodingFailedMidStream), .otherService)
        XCTAssertThrowsError(try JSONDecoder().decode(DeviceToken.self, from: Data("<html>".utf8))) { XCTAssertEqual(MatProblem($0), .otherService) }
        XCTAssertTrue(URLError(.cancelled).isMatCancelled)
        XCTAssertFalse(URLError(.timedOut).isMatCancelled)
    }

    /// The sign-in ended without a key: from MatKit, from MatCloud, or as the servers name it – never the text of the system, and MatMon's is English.
    func testASignInThatEndsHasItsKind() {
        XCTAssertEqual(MatProblem(DeviceSignInError.expired), .expired)
        XCTAssertEqual(MatProblem(CloudSignInError.expired), .expired)
        XCTAssertEqual(MatProblem(CloudSignInError.denied), .denied)
        let denied = MatAPIError.from(status: 400, data: Data(#"{"error":"access_denied","message":"The sign-in was refused."}"#.utf8))
        XCTAssertEqual(denied, MatAPIError(status: 400, message: "The sign-in was refused.", code: "access_denied"))
        XCTAssertEqual(MatProblem(denied), .denied)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 400, data: Data(#"{"error":"expired_token"}"#.utf8))), .expired)
        XCTAssertEqual(MatProblem(MatAPIError.from(status: 403, data: Data(#"{"error":"access_denied","message":"Das darf nur ein Administrator."}"#.utf8))),
                       .refused("Das darf nur ein Administrator."), "a refusal elsewhere keeps its own words")
        XCTAssertNil(MatAPIError.from(status: 400, data: Data(#"{"error":{"code":1},"message":"Nein."}"#.utf8)).code)
        XCTAssertEqual(MatAPIError.from(status: 400, data: Data(#"{"error":{"code":1},"message":"Nein."}"#.utf8)).message, "Nein.")
    }

    // MARK: the sign-in

    func testOnlyAPageOfTheWebIsOpened() {
        func page(_ text: String) -> URL? { DeviceStart(deviceCode: "d", userCode: "c", verificationUrl: text, interval: 3, expiresIn: 60).page }
        XCTAssertEqual(page("https://paper.example.com/Account/Apps/Link?code=X")?.host(), "paper.example.com")
        XCTAssertNotNil(page("http://10.0.0.5:4820/Link"))
        XCTAssertNil(page("paper.example.com/Account/Apps/Link"), "SFSafariViewController ends the app without a scheme")
        XCTAssertNil(page("javascript:alert(1)"))
        XCTAssertNil(page("https:///Link"))
        XCTAssertNil(page(""))
        XCTAssertNil(CloudLinkStart(code: "c", verificationUrl: "matcloud:x", pollToken: "p", expiresInSeconds: 60, intervalSeconds: 3).page)
    }

    /// Cancelled in the middle of a request: the app hears `CancellationError`, never "cancelled" as an error to show.
    func testCancellingInARequestIsNoError() async {
        StubProtocol.failure = URLError(.cancelled)
        defer { StubProtocol.failure = nil }
        let client = MatClient(baseURL: URL(string: "https://x.test/api/apps/v1")!, token: nil, session: StubProtocol.session())
        do {
            _ = try await DeviceSignIn.waitForToken(client, start: DeviceStart(deviceCode: "d", userCode: "c", verificationUrl: "https://x.test", interval: 1, expiresIn: 600)) { _ in }
            XCTFail("it was cancelled")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }

        let cloud = MatCloudClient(server: URL(string: "https://x.test")!, token: nil, userAgent: "Test/1", session: StubProtocol.session())
        do {
            _ = try await cloud.waitForLink(CloudLinkStart(code: "c", verificationUrl: "https://x.test", pollToken: "p", expiresInSeconds: 600, intervalSeconds: 1)) { _ in }
            XCTFail("it was cancelled")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
    }

    /// The person went to their mail for the second factor: iOS suspended the app and took its connection. The wait goes on when they come back.
    func testAConnectionTheSystemTookDoesNotEndTheWait() async throws {
        defer { StubProtocol.failure = nil }
        let taken = NSError(domain: NSPOSIXErrorDomain, code: 53)
        StubProtocol.failure = taken
        StubProtocol.answers["/api/apps/v1/device/poll"] = [.init(status: 200, body: #"{"token":"t","accountName":"Anna"}"#)]
        let client = MatClient(baseURL: URL(string: "https://x.test/api/apps/v1")!, token: nil, session: StubProtocol.session())
        var slept: [UInt64] = []
        let token = try await DeviceSignIn.waitForToken(client, start: DeviceStart(deviceCode: "d", userCode: "c", verificationUrl: "https://x.test", interval: 3600, expiresIn: 600)) {
            slept.append($0 / 1_000_000_000)
            if slept.count == 2 { StubProtocol.failure = nil }
        }
        XCTAssertEqual(token.token, "t")
        XCTAssertEqual(slept, [30, 30], "and no server makes the app sleep past the code")

        StubProtocol.failure = taken
        StubProtocol.answers["/api/v1/devices/link/poll"] = [.init(status: 200, body: #"{"state":"Denied"}"#)]
        let cloud = MatCloudClient(server: URL(string: "https://x.test")!, token: nil, userAgent: "Test/1", session: StubProtocol.session())
        var polls = 0
        do {
            _ = try await cloud.waitForLink(CloudLinkStart(code: "c", verificationUrl: "https://x.test", pollToken: "p", expiresInSeconds: 600, intervalSeconds: 1)) { _ in
                polls += 1
                if polls == 2 { StubProtocol.failure = nil }
            }
            XCTFail("it was refused")
        } catch {
            XCTAssertEqual(MatProblem(error), .denied)
        }
        XCTAssertEqual(polls, 2)
    }

    /// Two iPhones of one account need two names, or the server takes the key of the first when the second signs in.
    func testADeviceHasANameOfItsOwn() throws {
        let one = try XCTUnwrap(UUID(uuidString: "8C1B7C0E-5B8F-4B0B-9A53-0B6E7C1F5A11")), other = try XCTUnwrap(UUID(uuidString: "8C1B7C0E-5B8F-4B0B-9A53-0B6E7C1F5A12"))
        XCTAssertEqual(MatDevice.mark(of: one), MatDevice.mark(of: one))
        XCTAssertNotEqual(MatDevice.mark(of: one), MatDevice.mark(of: other))
        XCTAssertNotNil(MatDevice.mark(of: one).wholeMatch(of: #/[2-9B-DF-HJ-KM-NP-TV-Z]{4}/#), MatDevice.mark(of: one))
        XCTAssertEqual(MatDevice.label(nil, model: "iPhone", id: one), "iPhone (\(MatDevice.mark(of: one)))")
        XCTAssertEqual(MatDevice.label("  Kasse 2 ", model: "iPad", id: one), "Kasse 2 (\(MatDevice.mark(of: one)))")
        XCTAssertEqual(MatDevice.label(" ", model: "iPad", id: nil), "iPad")
        let marks = Set((0..<2000).map { _ in MatDevice.mark(of: UUID()) })
        XCTAssertGreaterThan(marks.count, 1980, "they hardly ever meet")
    }

    // MARK: MatCloud

    func testMatCloudHasSeveralNames() {
        let main = MatCloudAddress.main
        for name in ["https://matcloud.info", "https://cloud.thixapps.de", "https://cloud.bymat.net/", "https://Cloud.ThixApps.de"] {
            XCTAssertTrue(MatCloudAddress.isMatCloud(URL(string: name)!), name)
            XCTAssertTrue(MatCloudAddress.same(main, URL(string: name)!), name)
        }

        for name in ["http://matcloud.info", "https://matcloud.info:8443", "https://matcloud.info/x", "https://cloud.example.com", "https://matcloud.info.example.com"] {
            XCTAssertFalse(MatCloudAddress.isMatCloud(URL(string: name)!), name)
            XCTAssertFalse(MatCloudAddress.same(main, URL(string: name)!), name)
        }

        XCTAssertTrue(MatCloudAddress.same(URL(string: "https://cloud.example.com")!, URL(string: "https://cloud.example.com")!))
    }
}
