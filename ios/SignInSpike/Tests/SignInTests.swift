import Network
import XCTest
@testable import SignInSpike

/// What the spike can prove without a ChatGPT account: the PKCE values, the authorize URL, the
/// loopback's answers (on a real listener), the stream fold and the Keychain. The sign-in itself is
/// the run on Stas's iPhone.
final class PKCETests: XCTestCase {
    func testChallengeMatchesRFC7636AppendixB() {
        XCTAssertEqual(
            PKCE.challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
            "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
        )
    }

    func testRandomIsBase64urlWithoutPadding() {
        let a = PKCE.random(32)
        let b = PKCE.random(32)
        XCTAssertEqual(a.count, 43)
        XCTAssertNotEqual(a, b)
        XCTAssertNil(a.rangeOfCharacter(from: CharacterSet(charactersIn: "+/=")))
    }
}

final class AuthorizeURLTests: XCTestCase {
    private func query(_ url: URL) -> [String: String] {
        var out: [String: String] = [:]
        for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] {
            out[item.name] = item.value
        }
        return out
    }

    func testFormEscapesEverythingButUnreserved() {
        XCTAssertEqual(Form.escape("a b+c/=&?:"), "a%20b%2Bc%2F%3D%26%3F%3A")
        XCTAssertEqual(Form.escape("A-z0.9_~"), "A-z0.9_~")
        XCTAssertEqual(Form.encode([("x", "1 2"), ("y", "é")]), "x=1%202&y=%C3%A9")
    }

    func testFirstSignInRegistersAClient() {
        let url = Token.authorizeURL(clientId: nil, hostId: "urn:uuid:h", state: "S", verifier: "V")
        XCTAssertEqual(url.host, "auth.openai.com")
        XCTAssertEqual(url.path, "/api/accounts/authorize")
        let q = query(url)
        XCTAssertEqual(q["client_id"], "dynamic_agent_client")
        XCTAssertEqual(q["agent_name_hint"], "Fine Print")
        XCTAssertEqual(q["ext_agent_host_id"], "urn:uuid:h")
        XCTAssertEqual(q["redirect_uri"], "http://127.0.0.1:1455/auth/callback")
        XCTAssertEqual(q["scope"], SIWC.scope)
        XCTAssertEqual(q["resource"], "https://api.openai.com/v1")
        XCTAssertEqual(q["state"], "S")
        XCTAssertEqual(q["code_challenge_method"], "S256")
        XCTAssertEqual(q["code_challenge"], PKCE.challenge("V"))
        XCTAssertEqual(q["response_type"], "code")
        XCTAssertNotNil(q["nonce"])
        // The raw query is percent-encoded: no bare space, colon or slash in a value.
        XCTAssertFalse(url.query?.contains(" ") ?? true)
        XCTAssertTrue(url.absoluteString.contains("redirect_uri=http%3A%2F%2F127.0.0.1%3A1455%2Fauth%2Fcallback"))
    }

    func testLaterSignInKeepsItsClient() {
        let q = query(Token.authorizeURL(clientId: "oaiapp_x", hostId: "urn:uuid:h", state: "S", verifier: "V"))
        XCTAssertEqual(q["client_id"], "oaiapp_x")
        XCTAssertNil(q["agent_name_hint"])
    }
}

final class LoopbackAnswerTests: XCTestCase {
    private func request(_ target: String) -> String {
        "GET \(target) HTTP/1.1\r\nHost: 127.0.0.1:1455\r\nAccept: */*\r\n\r\n"
    }

    func testThisSignInsCallbackCarriesTheQuery() {
        let (status, page, query) = Loopback.answer(request("/auth/callback?code=abc&state=S&client_id=oaiapp_1"), expected: "S")
        XCTAssertEqual(status, "200 OK")
        XCTAssertTrue(page.contains("Signed in"))
        XCTAssertEqual(query?["code"], "abc")
        XCTAssertEqual(query?["client_id"], "oaiapp_1")
    }

    func testAnErrorCallbackStillEndsTheWait() {
        let (status, page, query) = Loopback.answer(request("/auth/callback?error=access_denied&state=S"), expected: "S")
        XCTAssertEqual(status, "200 OK")
        XCTAssertTrue(page.contains("did not finish"))
        XCTAssertEqual(query?["error"], "access_denied")
        XCTAssertNil(query?["code"])
    }

    func testAnOlderSignInIsTurnedAway() {
        let (status, _, query) = Loopback.answer(request("/auth/callback?code=abc&state=OLD"), expected: "S")
        XCTAssertEqual(status, "400 Bad Request")
        XCTAssertNil(query)
    }

    func testOtherPathsAndGarbage() {
        XCTAssertEqual(Loopback.answer(request("/favicon.ico"), expected: "S").0, "404 Not Found")
        XCTAssertEqual(Loopback.answer("", expected: "S").0, "400 Bad Request")
        XCTAssertNil(Loopback.answer(request("/favicon.ico"), expected: "S").2)
    }

    func testARequestCutShortIsNotACallback() {
        // No end to the request line: the query may be truncated, so it never ends the wait.
        let cut = Loopback.answer("GET /auth/callback?code=ab&state=S", expected: "S")
        XCTAssertEqual(cut.0, "400 Bad Request")
        XCTAssertNil(cut.2)
        let noVersion = Loopback.answer("GET /auth/callback?code=ab&state=S\r\n\r\n", expected: "S")
        XCTAssertEqual(noVersion.0, "400 Bad Request")
        XCTAssertNil(noVersion.2)
    }

    func testTheHeadIsCompleteOnlyAfterTheBlankLine() {
        XCTAssertFalse(Loopback.headComplete(Data("GET /auth/callback?code=abc&st".utf8)))
        XCTAssertFalse(Loopback.headComplete(Data("GET /auth/callback?code=abc&state=S HTTP/1.1\r\nHost: x\r\n".utf8)))
        XCTAssertTrue(Loopback.headComplete(Data(request("/auth/callback?code=abc&state=S").utf8)))
    }
}

/// A real listener on 127.0.0.1:1455 inside the test host, reached over URLSession.
final class LoopbackLiveTests: XCTestCase {
    private func get(_ path: String) async throws -> (Int, String) {
        let (data, response) = try await URLSession.shared.data(from: URL(string: "http://127.0.0.1:1455\(path)")!)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, String(decoding: data, as: UTF8.self))
    }

    func testOnlyThisSignInsCallbackEndsTheWait() async throws {
        let loopback = Loopback(expecting: "S")
        try await loopback.start()
        defer { loopback.stop() }
        async let wait = loopback.callback(timeout: 20)

        let (other, _) = try await get("/favicon.ico")
        XCTAssertEqual(other, 404)
        let (older, _) = try await get("/auth/callback?code=old&state=OLD")
        XCTAssertEqual(older, 400)
        let (ours, page) = try await get("/auth/callback?code=abc&state=S")
        XCTAssertEqual(ours, 200)
        XCTAssertTrue(page.contains("Signed in"))

        let query = try await wait
        XCTAssertEqual(query["code"], "abc")
    }

    /// Sends `parts` on one TCP connection, with a pause between them, and returns the whole answer.
    private func send(_ parts: [String]) async throws -> String {
        let connection = NWConnection(host: "127.0.0.1", port: 1455, using: .tcp)
        defer { connection.cancel() }
        try await withCheckedThrowingContinuation { (ready: CheckedContinuation<Void, Error>) in
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.stateUpdateHandler = nil
                    ready.resume()
                case .failed(let error), .waiting(let error):
                    connection.stateUpdateHandler = nil
                    ready.resume(throwing: error)
                default:
                    break
                }
            }
            connection.start(queue: DispatchQueue(label: "dev.nat20.signinspike.tests.client"))
        }
        for (index, part) in parts.enumerated() {
            if index > 0 { try await Task.sleep(nanoseconds: 300_000_000) }
            try await withCheckedThrowingContinuation { (sent: CheckedContinuation<Void, Error>) in
                connection.send(content: Data(part.utf8), completion: .contentProcessed { error in
                    if let error { sent.resume(throwing: error) } else { sent.resume() }
                })
            }
        }
        var answer = Data()
        while true {
            let (data, over): (Data?, Bool) = await withCheckedContinuation { got in
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
                    got.resume(returning: (data, isComplete || error != nil))
                }
            }
            if let data { answer.append(data) }
            if over || data == nil { break }
        }
        return String(decoding: answer, as: UTF8.self)
    }

    func testACallbackSplitAcrossPacketsIsReadWhole() async throws {
        let loopback = Loopback(expecting: "S")
        try await loopback.start()
        defer { loopback.stop() }
        async let wait = loopback.callback(timeout: 20)

        let answer = try await send([
            "GET /auth/callback?code=abc&st",
            "ate=S HTTP/1.1\r\nHost: 127.0.0.1:1455\r\n",
            "\r\n",
        ])
        XCTAssertTrue(answer.hasPrefix("HTTP/1.1 200 OK"), answer)
        XCTAssertTrue(answer.contains("Signed in"))

        let query = try await wait
        XCTAssertEqual(query["code"], "abc")
        XCTAssertEqual(query["state"], "S")
    }

    func testABackgroundTimeoutEndsTheWait() async {
        let loopback = Loopback(expecting: "S")
        loopback.fail(LoopbackError.backgroundTimeUp)
        do {
            _ = try await loopback.callback(timeout: 5)
            XCTFail("the wait should have ended")
        } catch {
            XCTAssertEqual("\(error)", LoopbackError.backgroundTimeUp.description)
        }
    }

    func testTheWaitTimesOut() async {
        let loopback = Loopback(expecting: "S")
        do {
            _ = try await loopback.callback(timeout: 0.2)
            XCTFail("the wait should have timed out")
        } catch {
            XCTAssertEqual("\(error)", LoopbackError.timedOut.description)
        }
    }

    func testAClosedSheetEndsTheWait() async {
        let loopback = Loopback(expecting: "S")
        loopback.fail(LoopbackError.closed)
        do {
            _ = try await loopback.callback(timeout: 5)
            XCTFail("the wait should have ended")
        } catch {
            XCTAssertEqual("\(error)", LoopbackError.closed.description)
        }
    }
}

final class StreamFoldTests: XCTestCase {
    func testFoldsTextAndUsage() {
        let lines = [
            "event: response.created",
            #"data: {"type":"response.created","response":{"id":"r1"}}"#,
            "",
            "event: response.output_text.delta",
            #"data: {"type":"response.output_text.delta","delta":"Стол "}"#,
            "",
            #"data: {"type":"response.output_text.delta","delta":"ждёт."}"#,
            #"data: {"type":"response.completed","response":{"model":"gpt-6.1-terra","usage":{"input_tokens":30,"input_tokens_details":{"cached_tokens":4},"output_tokens":5}}}"#,
            "data: [DONE]",
        ]
        var fold = StreamFold()
        let firsts = lines.map { fold.feed($0) }
        XCTAssertEqual(firsts.filter { $0 }.count, 1)
        XCTAssertEqual(firsts.firstIndex(of: true), 4)
        XCTAssertEqual(fold.text, "Стол ждёт.")
        XCTAssertEqual(fold.model, "gpt-6.1-terra")
        XCTAssertEqual(fold.inputTokens, 30)
        XCTAssertEqual(fold.cachedTokens, 4)
        XCTAssertEqual(fold.outputTokens, 5)
        XCTAssertNil(fold.failed)
    }

    func testAFailedStreamHasNoCompletedResponse() {
        var fold = StreamFold()
        _ = fold.feed(#"data: {"type":"response.failed","response":{"error":{"code":"server_error"}}}"#)
        XCTAssertEqual(fold.failed, "response.failed")
        XCTAssertNil(fold.completed)
    }
}

final class KeychainTests: XCTestCase {
    func testSetGetAndRemove() {
        let key = "test-\(UUID().uuidString)"
        Keychain.set(key, "one")
        XCTAssertEqual(Keychain.get(key), "one")
        Keychain.set(key, "two")
        XCTAssertEqual(Keychain.get(key), "two")
        Keychain.set(key, nil)
        XCTAssertNil(Keychain.get(key))
    }
}
