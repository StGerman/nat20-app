import Foundation
import Testing

@testable import SignIn

/// A token endpoint in the test: each request is recorded and answered by `answer`.
final class FakeTokenEndpoint: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var answer: (_ form: [String: String]) -> (Int, String) = { _ in (500, "{}") }
    nonisolated(unsafe) static var heard: [[String: String]] = []

    override static func canInit(with request: URLRequest) -> Bool { request.url?.host == "auth.test" }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let body = request.httpBodyStream.map(Self.read) ?? request.httpBody ?? Data()
        var form: [String: String] = [:]
        for pair in String(bytes: body, encoding: .utf8)?.split(separator: "&") ?? [] {
            let parts = pair.split(separator: "=", maxSplits: 1).map { String($0).removingPercentEncoding ?? "" }
            if parts.count == 2 { form[parts[0]] = parts[1] }
        }
        Self.heard.append(form)
        let (status, json) = Self.answer(form)
        let url = request.url ?? URL(fileURLWithPath: "/")
        let headers = ["content-type": "application/json"]
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)
        if let response { client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed) }
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

/// A clock the test moves.
final class Clock: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_000_000)
}

func session(_ store: MemoryStore, _ clock: Clock = Clock()) -> SignInSession {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [FakeTokenEndpoint.self]
    let endpoint = SIWC.https("auth.test", "/oauth/token")
    let tokens = TokenClient(endpoint: endpoint, session: URLSession(configuration: configuration))
    return SignInSession(store: store, tokens: tokens, now: { clock.now })
}

func grant(_ access: String, refresh: String? = nil, expires: Int = 3600) -> (Int, String) {
    let rotated = refresh.map { ",\"refresh_token\":\"\($0)\"" } ?? ""
    return (200, "{\"access_token\":\"\(access)\",\"expires_in\":\(expires)\(rotated)}")
}

@Suite(.serialized) struct SessionTests {
    init() { FakeTokenEndpoint.heard = [] }

    @Test func theFirstSignInKeepsTheHostTheIssuedClientAndTheRefreshToken() async throws {
        let store = MemoryStore()
        let signIn = session(store)
        let pending = try await signIn.begin()
        let host = try #require(store.get(.hostId))
        #expect(host.hasPrefix("urn:uuid:"))
        FakeTokenEndpoint.answer = { _ in grant("A1", refresh: "R1") }
        try await signIn.finish(pending, callback: ["state": pending.state, "code": "C", "client_id": "oaiapp_1"])
        #expect(store.get(.clientId) == "oaiapp_1")
        #expect(store.get(.refresh) == "R1")
        #expect(try await signIn.accessToken() == "A1")
        let exchange = try #require(FakeTokenEndpoint.heard.first)
        #expect(exchange["grant_type"] == "authorization_code")
        #expect(exchange["code_verifier"] == pending.verifier)
        // The host id is the same on the next sign-in.
        _ = try await signIn.begin()
        #expect(store.get(.hostId) == host)
    }

    @Test func aCallbackOfAnotherSignInIsRefused() async throws {
        let signIn = session(MemoryStore())
        let pending = try await signIn.begin()
        await #expect(throws: SignInError.callback("an older sign-in")) {
            try await signIn.finish(pending, callback: ["state": "other", "code": "C", "client_id": "oaiapp_1"])
        }
    }

    @Test func aTokenNearItsEndIsRefreshedAndTheRotatedRefreshTokenKept() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let clock = Clock()
        let signIn = session(store, clock)
        FakeTokenEndpoint.answer = { form in form["refresh_token"] == "R1" ? grant("A1", refresh: "R2") : grant("A2", refresh: "R3") }
        #expect(try await signIn.accessToken() == "A1")
        #expect(store.get(.refresh) == "R2")
        clock.now += 3600 - SignInSession.margin + 1
        #expect(try await signIn.accessToken() == "A2", "under five minutes left: refreshed")
        #expect(FakeTokenEndpoint.heard.last?["refresh_token"] == "R2")
        #expect(store.get(.refresh) == "R3")
    }

    @Test func aRefusedRefreshSignsOut() async throws {
        let store = MemoryStore([.hostId: "h", .clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        FakeTokenEndpoint.answer = { _ in (400, "{\"error\":\"invalid_grant\"}") }
        await #expect(throws: TokenError.refused(status: 400, error: "invalid_grant")) { try await signIn.refresh() }
        #expect(store.get(.refresh) == nil)
        #expect(store.get(.hostId) == "h", "the host id stays")
        await #expect(throws: SignInError.notSignedIn) { try await signIn.accessToken() }
    }

    @Test func anUnansweredRefreshKeepsTheSignIn() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        FakeTokenEndpoint.answer = { _ in (503, "{}") }
        await #expect(throws: TokenError.unavailable("HTTP 503")) { try await signIn.refresh() }
        #expect(store.get(.refresh) == "R1")
    }

    @Test func callersDuringARefreshShareIt() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        // The endpoint answers slowly, so the second caller arrives while the first refresh is in flight.
        FakeTokenEndpoint.answer = { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return grant("A1", refresh: "R2")
        }
        async let first = signIn.refresh()
        async let second = signIn.refresh()
        let tokens = try await [first, second]
        #expect(tokens == ["A1", "A1"])
        #expect(FakeTokenEndpoint.heard.count == 1, "one rotated refresh token is spent once")
    }

    @Test func aSignOutDuringTheCodeExchangeKeepsNothingItBrings() async throws {
        let store = MemoryStore()
        let signIn = session(store)
        let pending = try await signIn.begin()
        FakeTokenEndpoint.answer = { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return grant("A1", refresh: "R1")
        }
        let finished = Task { try await signIn.finish(pending, callback: ["state": pending.state, "code": "C", "client_id": "oaiapp_1"]) }
        try await Task.sleep(for: .milliseconds(50))
        try await signIn.signOut()
        await #expect(throws: SignInError.notSignedIn) { try await finished.value }
        #expect(store.get(.refresh) == nil)
    }

    @Test func aRefusedTokenSignsOutOnlyTheSignInThatGaveIt() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        FakeTokenEndpoint.answer = { _ in grant("A2", refresh: "R2") }
        #expect(try await signIn.refresh() == "A2")
        await signIn.refused("A1")
        #expect(await signIn.isSignedIn, "an older token's refusal leaves the sign-in")
        await signIn.refused("A2")
        #expect(await !signIn.isSignedIn)
    }

    @Test func aSignOutDuringARefreshKeepsNothingItBrings() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        FakeTokenEndpoint.answer = { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return grant("A1", refresh: "R2")
        }
        let refreshed = Task { try await signIn.refresh() }
        try await Task.sleep(for: .milliseconds(50))
        try await signIn.signOut()
        await #expect(throws: SignInError.notSignedIn) { _ = try await refreshed.value }
        #expect(store.get(.refresh) == nil)
    }

    @Test func aRefusalAfterASignOutAndANewSignInLeavesTheNewOne() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        FakeTokenEndpoint.answer = { _ in
            Thread.sleep(forTimeInterval: 0.2)
            return (400, "{\"error\":\"invalid_grant\"}")
        }
        let refreshed = Task { try await signIn.refresh() }
        try await Task.sleep(for: .milliseconds(50))
        try await signIn.signOut()
        try store.set(.refresh, "R9")
        _ = try? await refreshed.value
        #expect(store.get(.refresh) == "R9", "the new sign-in stays")
    }

    @Test func aShortGrantIsNotRefreshedOnEveryCall() async throws {
        let store = MemoryStore([.clientId: "oaiapp_1", .refresh: "R1"])
        let signIn = session(store)
        FakeTokenEndpoint.answer = { _ in grant("A1", refresh: "R2", expires: 300) }
        _ = try await signIn.accessToken()
        _ = try await signIn.accessToken()
        #expect(FakeTokenEndpoint.heard.count == 1)
    }

    /// Our server reads the ID token: it must carry the server's nonce, and say which client it was given to.
    @Test func aFinishedSignInSaysWhoForOurServer() async throws {
        let signIn = session(MemoryStore())
        let pending = try await signIn.begin(nonce: "ours")
        #expect(URLComponents(url: pending.url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "nonce" }?.value == "ours")
        FakeTokenEndpoint.answer = { _ in (200, #"{"access_token":"A","refresh_token":"R","id_token":"ID","expires_in":60}"#) }
        let who = try await signIn.finish(pending, callback: ["state": pending.state, "code": "C", "client_id": "oaiapp_1"])
        #expect(who == SignedInAs(idToken: "ID", clientId: "oaiapp_1"))
    }
}
