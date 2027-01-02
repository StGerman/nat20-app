import Foundation
import Network
import Testing

@testable import SignIn

// What sign-in can prove without a ChatGPT account (AGT-148; scope §4 row 1): the PKCE values, the
// authorize URL, the loopback's answers on a real listener, the token exchange and refresh against a
// stubbed endpoint, and what the session keeps. The sign-in itself is Stas's, on his iPhone.

@Test func challengeMatchesRFC7636AppendixB() {
    #expect(PKCE.challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
}

@Test func randomIsBase64urlWithoutPadding() {
    let first = PKCE.random(32)
    #expect(first.count == 43)
    #expect(first != PKCE.random(32))
    #expect(first.rangeOfCharacter(from: CharacterSet(charactersIn: "+/=")) == nil)
}

@Test func formEscapesEverythingButUnreserved() {
    #expect(Form.escape("a b+c/=&?:") == "a%20b%2Bc%2F%3D%26%3F%3A")
    #expect(Form.escape("A-z0.9_~") == "A-z0.9_~")
    #expect(Form.encode([("x", "1 2"), ("y", "é")]) == "x=1%202&y=%C3%A9")
}

private func query(_ url: URL) -> [String: String] {
    var out: [String: String] = [:]
    for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] { out[item.name] = item.value }
    return out
}

@Test func firstSignInRegistersAClient() {
    let url = PendingSignIn.authorizeURL(clientId: nil, hostId: "urn:uuid:h", state: "S", verifier: "V", nonce: "N")
    #expect(url.host == "auth.openai.com")
    #expect(url.path == "/api/accounts/authorize")
    let found = query(url)
    #expect(found["client_id"] == "dynamic_agent_client")
    #expect(found["agent_name_hint"] == "Fine Print")
    #expect(found["ext_agent_host_id"] == "urn:uuid:h")
    #expect(found["redirect_uri"] == "http://127.0.0.1:1455/auth/callback")
    #expect(found["scope"] == SIWC.scope)
    #expect(found["resource"] == "https://api.openai.com/v1")
    #expect(found["code_challenge"] == PKCE.challenge("V"))
    #expect(found["code_challenge_method"] == "S256")
    #expect(url.absoluteString.contains("redirect_uri=http%3A%2F%2F127.0.0.1%3A1455%2Fauth%2Fcallback"))
}

@Test func laterSignInsUseTheIssuedClient() {
    let found = query(PendingSignIn.authorizeURL(clientId: "oaiapp_1", hostId: "h", state: "S", verifier: "V", nonce: "N"))
    #expect(found["client_id"] == "oaiapp_1")
    #expect(found["agent_name_hint"] == nil)
}

@Test func theLoopbackAnswersOnlyThisSignInsCallback() {
    let good = LoopbackAnswer("GET /auth/callback?code=C&state=S&client_id=oaiapp_1 HTTP/1.1\r\n", expected: "S")
    #expect(good.status == "200 OK")
    #expect(good.query?["code"] == "C")
    #expect(LoopbackAnswer("GET /auth/callback?code=C&state=OLD HTTP/1.1\r\n", expected: "S").query == nil)
    #expect(LoopbackAnswer("GET /favicon.ico HTTP/1.1\r\n", expected: "S").status == "404 Not Found")
    // A request line cut short never hands over a truncated query.
    #expect(LoopbackAnswer("GET /auth/callback?code=C&sta", expected: "S").query == nil)
}

@Test func theLoopbackAnswersAsSoonAsTheRequestLineIsWhole() {
    #expect(LoopbackAnswer.lineComplete(Data("GET / HTTP/1.1\r\n".utf8)))
    #expect(!LoopbackAnswer.lineComplete(Data("GET / HTTP/1.1".utf8)))
}

@Test func theLoopbackHandsOverTheCallbackOnARealListener() async throws {
    let port = UInt16.random(in: 40_000...50_000)
    let loopback = Loopback(expecting: "S", port: port)
    try await loopback.start()
    defer { loopback.stop() }
    async let callback = loopback.callback(timeout: .seconds(10))
    let older = try #require(URL(string: "http://127.0.0.1:\(port)/auth/callback?code=X&state=OLD"))
    _ = try await URLSession.shared.data(from: older)
    let url = try #require(URL(string: "http://127.0.0.1:\(port)/auth/callback?code=C&state=S"))
    let (_, response) = try await URLSession.shared.data(from: url)
    #expect((response as? HTTPURLResponse)?.statusCode == 200)
    #expect(try await callback["code"] == "C")
}

@Test func anEndedWaitThrows() async throws {
    let loopback = Loopback(expecting: "S", port: UInt16.random(in: 50_001...60_000))
    loopback.end("the sheet was closed")
    await #expect(throws: LoopbackError.ended("the sheet was closed")) { try await loopback.callback(timeout: .seconds(5)) }
}
