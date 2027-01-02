import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Why a call to the lobby came to nothing.
public enum LobbyFailure: Error, Equatable, Sendable {
    /// The lobby answered with a refusal.
    case refused(Lobby.LobbyErrorCode)
    /// Nothing answered: no internet, or the lobby is down.
    case unreachable
    /// An answer this build cannot read.
    case unreadable(status: Int)
}

/// The lobby's routes over HTTPS (nat20-table `contract/protocol.md` §10). The account's token goes in a header,
/// never in an address, and nothing of ChatGPT's goes but the ID token of a sign-up.
public struct LobbyClient: Sendable {
    /// The lobby on Fly (nat20-table `deploy/fly/lobby`).
    public static let address = URL(string: "https://nat20-lobby.fly.dev")

    private let base: URL
    private let session: URLSession

    /// How long a story's table may take to open: the lobby starts a Machine for it and answers when it is ready.
    private static let opening: TimeInterval = 120

    /// `configuration` is for tests.
    public init(_ base: URL, configuration: URLSessionConfiguration? = nil) {
        self.base = base
        let config = configuration ?? .default
        config.timeoutIntervalForRequest = 20
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config)
    }

    public func nonce() async throws -> Lobby.SignUpNonce { try await call("GET", "nonce") }

    public func signUp(_ asked: Lobby.SignUp) async throws -> Lobby.SignedUp {
        try await call("POST", "signup", body: JSONEncoder().encode(asked))
    }

    public func adventures(in language: Lobby.Language, _ token: String) async throws -> Lobby.OfferList {
        try await call("GET", "adventures", query: [URLQueryItem(name: "language", value: language.rawValue)], token: token)
    }

    public func heroes(_ token: String) async throws -> Lobby.OwnHeroList { try await call("GET", "heroes", token: token) }

    public func stories(_ token: String) async throws -> Lobby.StoryList { try await call("GET", "stories", token: token) }

    /// A table this build of the app can talk to, whatever is newer there.
    public func open(_ asked: Lobby.OpenStory, _ token: String) async throws -> Lobby.StoryOpened {
        let wires = [URLQueryItem(name: "wires", value: Lobby.wires)]
        return try await call("POST", "open", query: wires, token: token, body: JSONEncoder().encode(asked))
    }

    public func deleteStory(_ id: String, _ token: String) async throws -> Lobby.StoryDeleted {
        try await call("DELETE", "stories/\(id)", token: token)
    }

    public func deleteAccount(_ token: String) async throws -> Lobby.AccountDeleted {
        try await call("DELETE", "account", token: token)
    }

    /// A hero's picture, by the path the other answers name.
    public func picture(_ path: String, _ token: String) async throws -> Data {
        let (data, status) = try await send(request("GET", "art/" + path, token: token))
        guard status == 200 else { throw failure(data, status: status) }
        return data
    }

    private func call<T: Decodable>(
        _ method: String, _ path: String, query: [URLQueryItem] = [], token: String? = nil, body: Data? = nil
    ) async throws -> T {
        var request = try request(method, path, query: query, token: token)
        request.httpBody = body
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "content-type") }
        if path == "open" { request.timeoutInterval = Self.opening }
        let (data, status) = try await send(request)
        guard (200..<300).contains(status) else { throw failure(data, status: status) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw LobbyFailure.unreadable(status: status)
        }
    }

    private func request(_ method: String, _ path: String, query: [URLQueryItem] = [], token: String?) throws -> URLRequest {
        guard var parts = URLComponents(url: base, resolvingAgainstBaseURL: false) else { throw LobbyFailure.unreachable }
        parts.path = "/" + path
        if !query.isEmpty { parts.queryItems = query }
        guard let url = parts.url else { throw LobbyFailure.unreachable }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "authorization") }
        return request
    }

    private func send(_ request: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw LobbyFailure.unreachable
        }
    }

    private func failure(_ data: Data, status: Int) -> LobbyFailure {
        guard let said = try? JSONDecoder().decode(Lobby.LobbyError.self, from: data) else { return .unreadable(status: status) }
        return .refused(said.code)
    }
}
