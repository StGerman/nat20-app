import Foundation
import Synchronization
import Testing

@testable import Relay

// The phone's relay with no model and no account (CON-35; design §6): the wire's frames, the SSE
// reader, a call against a stubbed Responses endpoint (verbatim stream, 401 refresh and retry, 429,
// no answer), and the client against a scripted table.

@Test func framesMatchTheTablesWire() throws {
    let hello = try #require(JSONSerialization.jsonObject(with: Data(DeviceMessage.hello.frame.utf8)) as? [String: Any])
    #expect(hello["type"] as? String == "hello")
    #expect(hello["wire"] as? Int == 1)
    #expect(hello["hash"] as? String == RelayWire.hash)
    #expect(DeviceMessage.done(id: "c1", status: 429, code: "x").frame == #"{"code":"x","id":"c1","status":429,"type":"done"}"#)
    #expect(DeviceMessage.done(id: "c1", status: 200, code: nil).frame == #"{"id":"c1","status":200,"type":"done"}"#)
    #expect(TableMessage(Data(#"{"type":"cancel","id":"c2"}"#.utf8)) == .cancel(id: "c2"))
    #expect(TableMessage(Data(#"{"type":"other"}"#.utf8)) == nil)
    guard case .call(let id, let body) = TableMessage(Data(#"{"type":"call","id":"c3","body":{"store":false}}"#.utf8)) else {
        Issue.record("not a call")
        return
    }
    #expect(id == "c3")
    #expect((try JSONSerialization.jsonObject(with: body) as? [String: Bool]) == ["store": false])
}

@Test func aCallsBodyIsWrittenWithItsKeysSorted() {
    let frame = #"{"type":"call","id":"c4","body":{"stream":true,"input":[{"role":"user","content":"x"}],"model":"m"}}"#
    guard case .call(_, let body) = TableMessage(Data(frame.utf8)) else {
        Issue.record("not a call")
        return
    }
    #expect(String(bytes: body, encoding: .utf8) == #"{"input":[{"content":"x","role":"user"}],"model":"m","stream":true}"#)
}

@Test func theSSEReaderGivesEachPayloadVerbatim() {
    var reader = SSEReader()
    let lines = ["event: response.created", #"data: {"a":1}"#, "", "data: one", "data:two", "", "data: last"]
    let payloads = lines.compactMap { reader.feed($0) } + [reader.finish()].compactMap { $0 }
    #expect(payloads == [#"{"a":1}"#, "one\ntwo", "last"])
}

/// A Responses endpoint in the test: answers each request by its number from 1.
final class FakeResponses: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var answer: (_ n: Int, _ auth: String?) -> (Int, String) = { _, _ in (500, "") }
    nonisolated(unsafe) static var heard: [String?] = []
    /// Each request's session headers, in `CallRunner.sessionHeaders`' order.
    nonisolated(unsafe) static var sessions: [[String?]] = []

    override static func canInit(with request: URLRequest) -> Bool { request.url?.host == "responses.test" }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let auth = request.value(forHTTPHeaderField: "authorization")
        Self.heard.append(auth)
        Self.sessions.append(CallRunner.sessionHeaders.map { request.value(forHTTPHeaderField: $0) })
        let (status, body) = Self.answer(Self.heard.count, auth)
        let url = request.url ?? URL(fileURLWithPath: "/")
        if let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: [:]) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// How many times a call forgot the sign-in.
final class SignOuts: Sendable {
    private let count = Mutex(0)
    func add() { count.withLock { $0 += 1 } }
    var all: Int { count.withLock { $0 } }
}

struct Tokens: TokenSource {
    var refreshWorks = true
    var signedIn = false
    var signOuts = SignOuts()
    var isSignedIn: Bool { signedIn }
    func refused(_ token: String) async { signOuts.add() }
    func accessToken() async throws -> String { "old" }
    func refresh() async throws -> String {
        guard refreshWorks else { throw URLError(.userAuthenticationRequired) }
        return "new"
    }
}

/// Payloads a call sent, in order.
actor Sent {
    var payloads: [String] = []
    func add(_ payload: String) { payloads.append(payload) }
}

func runner(_ tokens: Tokens = Tokens()) -> CallRunner {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [FakeResponses.self]
    let url = URL(fileURLWithPath: "/v1/responses").absoluteURL
    var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
    parts?.scheme = "https"
    parts?.host = "responses.test"
    return CallRunner(url: parts?.url ?? url, session: URLSession(configuration: configuration), tokens: tokens)
}

/// Every test that sets `FakeResponses`' answer, one at a time: its state is shared.
@Suite(.serialized) enum UsesFakeResponses {}

extension UsesFakeResponses {
    @Suite struct CallRunnerTests {
        init() {
            FakeResponses.heard = []
            FakeResponses.sessions = []
        }

        @Test func aCallStreamsEveryPayloadVerbatim() async {
            FakeResponses.answer = { _, _ in (200, "event: x\ndata: {\"type\":\"a\"}\n\ndata: {\"type\":\"b\"}\n\n") }
            let sent = Sent()
            let end = await runner().run(body: Data("{}".utf8)) { await sent.add($0) }
            #expect(end == CallRunner.End(status: 200, code: nil, signedOut: false))
            #expect(await sent.payloads == [#"{"type":"a"}"#, #"{"type":"b"}"#])
            #expect(FakeResponses.heard == ["Bearer old"])
        }

        @Test func a401RefreshesOnceAndTriesAgain() async {
            FakeResponses.answer = { _, auth in auth == "Bearer new" ? (200, "data: ok\n\n") : (401, "{}") }
            let end = await runner().run(body: Data("{}".utf8)) { _ in }
            #expect(end.status == 200)
            #expect(FakeResponses.heard == ["Bearer old", "Bearer new"])
        }

        @Test func aBodysSessionGoesInTheHeadersOfEveryTry() async {
            FakeResponses.answer = { _, auth in auth == "Bearer new" ? (200, "data: ok\n\n") : (401, "{}") }
            _ = await runner().run(body: Data(#"{"prompt_cache_key":"s1"}"#.utf8)) { _ in }
            #expect(FakeResponses.sessions == [["s1", "s1"], ["s1", "s1"]])
        }

        @Test func aBodyWithNoSessionSendsNoSessionHeader() async {
            FakeResponses.answer = { _, _ in (200, "data: ok\n\n") }
            _ = await runner().run(body: Data("{}".utf8)) { _ in }
            #expect(FakeResponses.sessions == [[nil, nil]])
        }

        @Test func a401AfterAGoodRefreshForgetsTheSignIn() async {
            FakeResponses.answer = { _, _ in (401, "{}") }
            let tokens = Tokens()
            let end = await runner(tokens).run(body: Data("{}".utf8)) { _ in }
            #expect(end == CallRunner.End(status: 401, code: nil, signedOut: true))
            #expect(tokens.signOuts.all == 1)
        }

        @Test func a401WhileANewerSignInStaysIsNoAnswer() async {
            FakeResponses.answer = { _, _ in (401, "{}") }
            let end = await runner(Tokens(signedIn: true)).run(body: Data("{}".utf8)) { _ in }
            #expect(end == CallRunner.End(status: 0, code: nil, signedOut: false))
        }

        @Test func aRefreshThatFailsEndsSignedOut() async {
            FakeResponses.answer = { _, _ in (401, "{}") }
            let end = await runner(Tokens(refreshWorks: false)).run(body: Data("{}".utf8)) { _ in }
            #expect(end == CallRunner.End(status: 401, code: nil, signedOut: true))
        }

        @Test func aRefreshWithNoAnswerKeepsTheSignInAndIsNoAnswer() async {
            FakeResponses.answer = { _, _ in (401, "{}") }
            let end = await runner(Tokens(refreshWorks: false, signedIn: true)).run(body: Data("{}".utf8)) { _ in }
            #expect(end == CallRunner.End(status: 0, code: nil, signedOut: false))
        }

        @Test func theLimitComesBackWithItsCode() async {
            FakeResponses.answer = { _, _ in (429, #"{"error":{"code":"subscription_sharing_usage_limit_exceeded","message":"m"}}"#) }
            let end = await runner().run(body: Data("{}".utf8)) { _ in }
            #expect(end == CallRunner.End(status: 429, code: "subscription_sharing_usage_limit_exceeded", signedOut: false))
        }
    }
}
