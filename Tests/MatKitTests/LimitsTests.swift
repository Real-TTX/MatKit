import XCTest
@testable import MatKit

/// The small print: pauses, ends, marks and ranges a change could move without any other test noticing it.
final class LimitsTests: XCTestCase {
    override func setUp() {
        StubProtocol.answers = [:]
        StubProtocol.requests = []
        StubProtocol.failure = nil
    }

    private var client: MatClient { MatClient(baseURL: URL(string: "https://x.test/api/apps/v1")!, token: nil, session: StubProtocol.session()) }

    private func start(interval: Int) -> DeviceStart {
        DeviceStart(deviceCode: "d", userCode: "c", verificationUrl: "https://x.test/Link", interval: interval, expiresIn: 600)
    }

    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    func testAFileOfSeveralPiecesArrivesWhole() throws {
        let folder = try folder(), file = folder.appendingPathComponent("video.mov"), output = folder.appendingPathComponent("body")
        var bytes = Data(count: 9 << 20)
        for index in stride(from: 0, to: bytes.count, by: 65_537) { bytes[index] = UInt8(truncatingIfNeeded: index >> 16) }
        try bytes.write(to: file)
        try MultipartBody(boundary: "B").write(fields: [], fileField: "file", fileName: "video.mov", mimeType: "video/quicktime", file: file, to: output)
        let written = try Data(contentsOf: output)
        let head = try XCTUnwrap(written.range(of: Data("video/quicktime\r\n\r\n".utf8))).upperBound
        XCTAssertTrue(Data(written[head..<(written.count - "\r\n--B--\r\n".utf8.count)]) == bytes, "\(written.count) bytes of \(bytes.count)")
    }

    func testWithoutItsFileThereIsNoBody() throws {
        let folder = try folder(), output = folder.appendingPathComponent("body")
        XCTAssertThrowsError(try MultipartBody().write(fields: [], fileField: "file", fileName: "a.jpg", mimeType: "image/jpeg", file: folder.appendingPathComponent("gone"), to: output))
        XCTAssertFalse(FileManager.default.fileExists(atPath: output.path))
    }

    func testAServerThatNamesNoIntervalIsAskedOnceASecond() async throws {
        StubProtocol.answers["/api/apps/v1/device/poll"] = [.init(status: 428, body: "{}"), .init(status: 200, body: #"{"token":"t"}"#)]
        var slept: [UInt64] = []
        _ = try await DeviceSignIn.waitForToken(client, start: start(interval: 0)) { slept.append($0) }
        XCTAssertEqual(slept, [1_000_000_000, 1_000_000_000])
    }

    func testAnAnswerThatDecidesEndsTheWait() async {
        for status in [401, 403, 404, 500] {
            StubProtocol.requests = []
            StubProtocol.answers["/api/apps/v1/device/poll"] = [.init(status: status, body: ""), .init(status: 200, body: #"{"token":"t"}"#)]
            do {
                _ = try await DeviceSignIn.waitForToken(client, start: start(interval: 1)) { _ in }
                XCTFail("\(status) must end it")
            } catch {
                XCTAssertEqual((error as? MatAPIError)?.status, status)
                XCTAssertEqual(StubProtocol.requests.count, 1)
            }
        }
    }

    func testTheMarkOfADeviceStaysTheSameInEveryVersion() throws {
        XCTAssertEqual(MatDevice.mark(of: try XCTUnwrap(UUID(uuidString: "8C1B7C0E-5B8F-4B0B-9A53-0B6E7C1F5A11"))), "SXC5")
    }

    func testThePauseWhileTheSystemAsks() async throws {
        final class Log: @unchecked Sendable { var asked = 0, slept: [UInt64] = [] }
        let log = Log()
        _ = try await MatServer.reach(URL(string: "http://192.168.1.20:4820")!, sleep: { log.slept.append($0) }) { _ -> Int in
            log.asked += 1
            guard log.asked > 1 else { throw URLError(.notConnectedToInternet) }
            return 1
        }
        XCTAssertEqual(log.slept, [2_000_000_000])
    }

    func testCancelledWhileTheRootIsAsked() async {
        do {
            _ = try await MatServer.reach(URL(string: "https://do.example.com/Login")!) { server -> Int in
                throw server.path().isEmpty ? URLError(.cancelled) : MatAPIError.from(status: 404, data: Data())
            }
            XCTFail("it was cancelled")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
    }

    func testTheOwnNetworkHasMoreThanThreeRanges() {
        for name in ["https://127.0.0.1", "https://169.254.3.4", "https://100.64.0.1", "https://[::1]:4820"] {
            XCTAssertNotNil(MatServer.withoutEncryption(URL(string: name)!), name)
        }
    }

    /// An app that compares the address it kept with `==` would have a second account at its own server, were the letters changed here (0.3.0 did).
    func testAnAddressStaysAsTyped() {
        XCTAssertEqual(MatServer.normalize("Do.Example.com/MatDo/")?.absoluteString, "https://Do.Example.com/MatDo")
        XCTAssertEqual(MatServer.normalize("https://Gate.Example.com"), URL(string: "https://Gate.Example.com"))
        XCTAssertEqual(MatServer.normalize("http://NAS:4820")?.absoluteString, "http://NAS:4820")
    }

    /// "Do.Example.com" is typed or pasted easily, and it is no second server.
    func testCapitalLettersMakeNoOtherServer() throws {
        func same(_ a: String, _ b: String) throws -> Bool { MatServer.same(try XCTUnwrap(MatServer.normalize(a)), try XCTUnwrap(MatServer.normalize(b))) }
        XCTAssertTrue(try same("HTTP://NAS:4820", "http://nas:4820"))
        XCTAssertTrue(try same("https://[FE80::1]:4820", "https://[fe80::1]:4820"))
        XCTAssertTrue(try same("https://Müller.example.com", "https://müller.example.com"))
        XCTAssertFalse(try same("https://example.com/Do", "https://example.com/do"), "a path is told apart by its letters")
        XCTAssertTrue(try same("https://Do.example.com", "https://do.example.com/"))
        XCTAssertTrue(try same("https://do.example.com:443", "https://do.example.com"))
        XCTAssertFalse(try same("https://do.example.com", "http://do.example.com"))
        XCTAssertFalse(try same("https://do.example.com:4820", "https://do.example.com"))
        XCTAssertFalse(try same("https://example.com/do", "https://example.com/photo"))
        XCTAssertTrue(MatCloudAddress.same(try XCTUnwrap(URL(string: "https://Cloud.example.com")), try XCTUnwrap(URL(string: "https://cloud.example.com"))))
        XCTAssertFalse(MatCloudAddress.same(try XCTUnwrap(URL(string: "https://cloud.example.com")), MatCloudAddress.main))
    }

    /// Apple calls these otherwise than HTTP does: from a gateway they are names, not words of the server.
    func testTheNameOfAStatusIsNoMessage() {
        for (status, name) in [(408, "Request Timeout"), (413, "Payload Too Large"), (413, "Request Entity Too Large"), (429, "Too Many Requests"), (504, "Gateway Timeout"), (504, "Gateway Time-out")] {
            XCTAssertFalse(MatAPIError(status: status, message: name).hasOwnMessage, name)
        }
        XCTAssertTrue(MatAPIError(status: 429, message: "Zu viele Versuche. Warte eine Minute.").hasOwnMessage)
    }
}
