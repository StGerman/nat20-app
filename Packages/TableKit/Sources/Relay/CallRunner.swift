import Foundation

/// Where the device gets its ChatGPT token: the app's `SignInSession`, or a stand-in in tests.
public protocol TokenSource: Sendable {
    /// A token good for a while, refreshing first when needed.
    func accessToken() async throws -> String
    /// A new token now, as after a 401.
    func refresh() async throws -> String
    /// Whether a sign-in is kept: a token that failed for want of a network leaves it.
    var isSignedIn: Bool { get async }
    /// The model refused this fresh token: forget the sign-in, if it is still the one that gave it.
    func refused(_ token: String) async
}

/// One call the table handed over (CON-35): POSTs the body as it is with the device's token, and
/// hands back every SSE payload verbatim, then how it ended.
public struct CallRunner: Sendable {
    /// OpenAI's Responses endpoint, where every call goes.
    public static let openAI: URL = {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "api.openai.com"
        parts.path = "/v1/responses"
        guard let url = parts.url else { preconditionFailure("the Responses URL") }
        return url
    }()

    let url: URL
    let session: URLSession
    let tokens: TokenSource

    public init(url: URL = CallRunner.openAI, session: URLSession = .shared, tokens: TokenSource) {
        self.url = url
        self.session = session
        self.tokens = tokens
    }

    /// The end of one call: what goes into `done`, and whether the device is now signed out.
    public struct End: Equatable, Sendable {
        public let status: Int
        public let code: String?
        public let signedOut: Bool
    }

    /// Runs the call; `send` gets each payload as it comes. A 401 refreshes once and tries again
    /// before anything was streamed; a second 401, or a refresh that fails, ends signed out. A second
    /// 401 forgets the sign-in too: the refresh stored good-looking tokens the model will not take.
    public func run(body: Data, send: @Sendable (String) async -> Void) async -> End {
        guard let token = try? await tokens.accessToken() else { return await noToken() }
        let first = await post(body, token: token, send: send)
        guard first.status == 401 else { return first }
        guard let fresh = try? await tokens.refresh() else { return await noToken() }
        let second = await post(body, token: fresh, send: send)
        guard second.status == 401 else { return second }
        // A call cancelled meanwhile says nothing about the sign-in: a new one may have come since.
        guard !Task.isCancelled else { return End(status: 0, code: nil, signedOut: false) }
        await tokens.refused(fresh)
        // A newer sign-in that outlived the refusal answers the next try: no answer now, not signed out.
        guard await !tokens.isSignedIn else { return End(status: 0, code: nil, signedOut: false) }
        return End(status: 401, code: second.code, signedOut: true)
    }

    /// No token: signed out when the sign-in is gone, or no answer (tried again) when only the network failed.
    private func noToken() async -> End {
        await tokens.isSignedIn ? End(status: 0, code: nil, signedOut: false) : End(status: 401, code: nil, signedOut: true)
    }

    /// The headers that keep a session's calls where ChatGPT cached them; without them the calls
    /// spread over machines that share no cache (nat20-table AGT-198).
    static let sessionHeaders = ["session-id", "session_id"]

    /// The session a body belongs to: its `prompt_cache_key`, the one field of a body the device reads.
    static func session(of body: Data) -> String? {
        struct Named: Decodable {
            let session: String?
            enum CodingKeys: String, CodingKey { case session = "prompt_cache_key" }
        }
        return try? JSONDecoder().decode(Named.self, from: body).session
    }

    private func post(_ body: Data, token: String, send: @Sendable (String) async -> Void) async -> End {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("Bearer \(token)", forHTTPHeaderField: "authorization")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue("text/event-stream", forHTTPHeaderField: "accept")
        if let id = Self.session(of: body) {
            for name in Self.sessionHeaders { request.setValue(id, forHTTPHeaderField: name) }
        }
        do {
            let (bytes, response) = try await session.bytes(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else { return End(status: status, code: await Self.code(bytes), signedOut: false) }
            // Not `bytes.lines`: it drops the blank lines that end each SSE event.
            var reader = SSEReader()
            var line = Data()
            for try await byte in bytes {
                guard byte == UInt8(ascii: "\n") else {
                    line.append(byte)
                    continue
                }
                let text = String(bytes: line, encoding: .utf8) ?? ""
                line = Data()
                if let payload = reader.feed(text.hasSuffix("\r") ? String(text.dropLast()) : text) { await send(payload) }
            }
            if !line.isEmpty, let payload = reader.feed(String(bytes: line, encoding: .utf8) ?? "") { await send(payload) }
            if let payload = reader.finish() { await send(payload) }
            return End(status: 200, code: nil, signedOut: false)
        } catch {
            return End(status: 0, code: nil, signedOut: false)
        }
    }

    /// The error body's `error.code`, never anything about the account.
    private static func code(_ bytes: URLSession.AsyncBytes) async -> String? {
        var data = Data()
        do {
            for try await byte in bytes {
                guard data.count < 64 * 1024 else { break }
                data.append(byte)
            }
        } catch {
            return nil
        }
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        return (body?["error"] as? [String: Any])?["code"] as? String
    }
}
