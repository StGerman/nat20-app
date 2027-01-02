import Foundation
import SignIn
import Synchronization
import Testing

@testable import Cloud

/// The lobby in the test: each request is recorded and answered by `answer`.
final class FakeLobby: URLProtocol, @unchecked Sendable {
    private struct Served {
        var answer: @Sendable (_ request: URLRequest) -> (Int, String)? = { _ in nil }
        var heard: [String] = []
        var failures: [URLError.Code?] = []
        var troubles: [String] = []
    }

    private static let served = Mutex(Served())

    static var heard: [String] { served.withLock { $0.heard } }

    static func answer(_ answer: @escaping @Sendable (_ request: URLRequest) -> (Int, String)?) {
        served.withLock { $0.answer = answer }
    }

    /// The next requests come to nothing, each for its own reason; with nil one is answered.
    static func fails(_ failures: URLError.Code?...) { served.withLock { $0.failures = failures } }

    static func trouble(_ why: String) { served.withLock { $0.troubles.append(why) } }

    static var troubles: [String] { served.withLock { $0.troubles } }

    static func reset() { served.withLock { $0 = Served() } }

    override static func canInit(with request: URLRequest) -> Bool { request.url?.host == "lobby.test" }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let asked = [request.httpMethod ?? "", request.url?.path() ?? "", request.value(forHTTPHeaderField: "authorization") ?? ""]
        let (answer, failure) = Self.served.withLock { served in
            served.heard.append(asked.joined(separator: " "))
            return (served.answer, served.failures.isEmpty ? nil : served.failures.removeFirst())
        }
        if let failure {
            client?.urlProtocol(self, didFailWithError: URLError(failure))
            return
        }
        guard let (status, json) = answer(request), let url = request.url,
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// The account on the phone: its token goes to the lobby alone, and is forgotten when the lobby no longer knows it.
@Suite(.serialized) struct CloudAccountTests {
    private let store = MemoryStore()

    init() { FakeLobby.reset() }

    private func account() throws -> CloudAccount {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeLobby.self]
        let base = try #require(URL(string: "https://lobby.test"))
        return CloudAccount(store: store, lobby: LobbyClient(base, configuration: configuration, pause: .zero, trouble: FakeLobby.trouble))
    }

    @Test func aSignUpKeepsTheTokenAndTheNextCallsCarryIt() async throws {
        let account = try account()
        FakeLobby.answer { request in
            switch request.url?.path() {
            case "/nonce": (200, #"{"nonce":"N1","expires_in_s":600}"#)
            case "/signup": (200, #"{"account_token":"T1"}"#)
            default: (200, #"{"stories":[{"id":"s1","title":"Mill","hero":"Wren","language":"en","last_played":"2027-01-01T20:00:00Z"}]}"#)
            }
        }
        #expect(try await account.nonce() == "N1")
        #expect(await !account.isOpen)
        try await account.signUp(SignedInAs(idToken: "ID", clientId: "C"))
        #expect(store.get(.account) == "T1")
        #expect(try await account.stories().map(\.id) == ["s1"])
        #expect(FakeLobby.heard == ["GET /nonce ", "POST /signup ", "GET /stories Bearer T1"])
    }

    @Test func aSignUpAnsweredAfterTheAccountWasForgottenIsNotKept() async throws {
        let account = try account()
        let (asked, asks) = AsyncStream.makeStream(of: Void.self)
        let answered = DispatchSemaphore(value: 0)
        FakeLobby.answer { _ in
            asks.yield()
            answered.wait()
            return (200, #"{"account_token":"T1"}"#)
        }
        async let signedIn = account.signedIn(SignedInAs(idToken: "ID", clientId: "C"), withNonce: true)
        for await _ in asked { break }
        await account.forget()
        answered.signal()
        _ = await signedIn
        #expect(await !account.isOpen)
    }

    @Test func aSignInLeavesNoOtherPlayersToken() async throws {
        let account = try account()
        let player = SignedInAs(idToken: "ID", clientId: "C")
        try store.set(.account, "another's")
        FakeLobby.answer { _ in nil }
        #expect(await !account.signedIn(player, withNonce: true))
        #expect(await !account.isOpen)
        try store.set(.account, "another's")
        #expect(await !account.signedIn(nil, withNonce: true))
        #expect(await !account.isOpen)
        FakeLobby.answer { _ in (200, #"{"account_token":"T1"}"#) }
        #expect(await !account.signedIn(player, withNonce: true))
        #expect(store.get(.account) == "T1")
    }

    @Test func thePlayerWhoSignsInAgainKeepsTheirAccount() async throws {
        let account = try account()
        let ann = SignedInAs(idToken: "h.eyJzdWIiOiJhbm4ifQ.s", clientId: "C")
        let ben = SignedInAs(idToken: "h.eyJzdWIiOiJiZW4ifQ.s", clientId: "C")
        #expect([ann.subject, ben.subject] == ["ann", "ben"])
        FakeLobby.answer { _ in (200, #"{"account_token":"T1"}"#) }
        #expect(await !account.signedIn(ann, withNonce: true))
        FakeLobby.answer { _ in nil }
        #expect(await account.signedIn(ann, withNonce: false))
        #expect(store.get(.account) == "T1")
        #expect(await !account.signedIn(ben, withNonce: false))
        #expect(await !account.isOpen, "the token was Ann's")
        await account.forget()
        #expect(await !account.signedIn(ben, withNonce: false), "a forgotten account is nobody's")
    }

    @Test func aTableIsAskedForWithTheWiresThisAppSpeaks() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.answer { request in
            request.url?.query() == "wires=\(Lobby.wires)"
                ? (409, #"{"code":"other_build","message":"No table here speaks this app's wires and can open it."}"#)
                : (200, #"{"link":"fineprint://table"}"#)
        }
        await #expect(throws: LobbyFailure.refused(.otherBuild)) { try await account.open(.continue(.init(story: "s1"))) }
        #expect(FakeLobby.heard == ["POST /open Bearer T1"])
        #expect(await account.isOpen)
    }

    @Test func aTableWhoseAnswerIsLostIsAskedForAgain() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.answer { _ in (200, #"{"link":"fineprint://table"}"#) }
        FakeLobby.fails(.networkConnectionLost, .notConnectedToInternet)
        #expect(try await account.open(.continue(.init(story: "s1"))).link == "fineprint://table")
        #expect(FakeLobby.heard == ["POST /open Bearer T1", "GET /nonce ", "GET /nonce ", "POST /open Bearer T1"])
        #expect(FakeLobby.troubles.count == 1)
        #expect(FakeLobby.troubles.first?.hasPrefix("POST /open: ") == true)
    }

    @Test func aTableIsAskedForThreeTimesAtMost() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.answer { _ in (200, "{}") }
        FakeLobby.fails(.timedOut, nil, .timedOut, nil, .timedOut)
        await #expect(throws: LobbyFailure.unreachable) { try await account.open(.continue(.init(story: "s1"))) }
        #expect(FakeLobby.heard.filter { $0.hasPrefix("POST /open") }.count == 3)
    }

    @Test func aNetworkThatLetsNothingThroughIsNotAskedForATableAgain() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.fails(.timedOut, .timedOut, .timedOut, .timedOut)
        await #expect(throws: LobbyFailure.unreachable) { try await account.open(.continue(.init(story: "s1"))) }
        #expect(FakeLobby.heard == ["POST /open Bearer T1", "GET /nonce ", "GET /nonce ", "GET /nonce "])
        // With no network from the start nothing is waited for.
        FakeLobby.reset()
        await #expect(throws: LobbyFailure.unreachable) { try await account.open(.continue(.init(story: "s1"))) }
        #expect(FakeLobby.heard == ["POST /open Bearer T1"])
    }

    @Test func aTokenTheLobbyDoesNotKnowIsForgotten() async throws {
        try store.set(.account, "old")
        let account = try account()
        FakeLobby.answer { _ in (401, #"{"code":"no_account","message":"No account has this token."}"#) }
        await #expect(throws: LobbyFailure.refused(.noAccount)) { try await account.heroes() }
        #expect(await !account.isOpen)
        await #expect(throws: LobbyFailure.refused(.noAccount)) { try await account.heroes() }
        #expect(FakeLobby.heard.count == 1, "with no token nothing is asked")
    }

    @Test func anAccountIsForgottenHereOnlyOnceItIsGoneThere() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.answer { _ in nil }
        await #expect(throws: LobbyFailure.unreachable) { try await account.delete() }
        #expect(await account.isOpen)
        FakeLobby.answer { _ in (200, #"{"done":true}"#) }
        try await account.delete()
        #expect(await !account.isOpen)
    }

    @Test func anAccountDeletedLateLeavesTheNextPlayersAlone() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.answer { [store] _ in
            try? store.set(.account, "T2")
            return (200, #"{"done":true}"#)
        }
        try await account.delete()
        #expect(store.get(.account) == "T2")
        #expect(FakeLobby.heard == ["DELETE /account Bearer T1"])
    }

    @Test func aStoryTheLobbyNoLongerHasIsDeletedAlready() async throws {
        try store.set(.account, "T1")
        let account = try account()
        FakeLobby.answer { _ in (404, #"{"code":"no_story","message":"No such story."}"#) }
        try await account.deleteStory("s1")
        FakeLobby.answer { _ in (502, "<html>") }
        await #expect(throws: LobbyFailure.unreadable(status: 502)) { try await account.deleteStory("s1") }
    }
}
