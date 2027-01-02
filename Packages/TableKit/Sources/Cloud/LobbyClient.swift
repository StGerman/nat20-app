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

    private let pause: Duration
    private let trouble: @Sendable (String) -> Void

    /// How long each asking for a story's table waits: the lobby starts a Machine for it and answers when it is ready,
    /// most often in ten seconds. An answer lost on its way, as when the phone changes its network, is asked for again:
    /// the lobby gives the table it has started, and never a second one.
    private static let opening: [TimeInterval] = [20, 40, 60]

    /// `trouble` hears why an answer did not come, for the developer's screen. `configuration` and `pause`, the time
    /// before the lobby is asked whether it is there, are for tests.
    public init(
        _ base: URL, configuration: URLSessionConfiguration? = nil, pause: Duration = .seconds(3),
        trouble: @escaping @Sendable (String) -> Void = { _ in }
    ) {
        (self.base, self.pause, self.trouble) = (base, pause, trouble)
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
        guard status == 200 else { throw failure(data, status: status, of: "GET /art") }
        return data
    }

    private func call<T: Decodable>(
        _ method: String, _ path: String, query: [URLQueryItem] = [], token: String? = nil, body: Data? = nil
    ) async throws -> T {
        var request = try request(method, path, query: query, token: token)
        request.httpBody = body
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "content-type") }
        let (data, status) = try await send(request, waits: path == "open" ? Self.opening : [])
        guard (200..<300).contains(status) else { throw failure(data, status: status, of: Self.name(request)) }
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

    /// Sends `request`, and once more for each further one of `waits` while its answer is lost on the way and the lobby
    /// can still be reached.
    private func send(_ request: URLRequest, waits: [TimeInterval] = []) async throws -> (Data, Int) {
        var (request, waits) = (request, waits[...])
        while true {
            if let wait = waits.popFirst() { request.timeoutInterval = wait }
            do {
                let (data, response) = try await session.data(for: request)
                return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
            } catch {
                let code = (error as? URLError)?.code
                guard code != .cancelled, !Task.isCancelled else { throw LobbyFailure.unreachable }
                trouble("\(Self.name(request)): \(error.localizedDescription) (\(code?.rawValue ?? 0))")
                let lost = code == .timedOut || code == .networkConnectionLost
                guard lost, !waits.isEmpty, await answers() else { throw LobbyFailure.unreachable }
            }
        }
    }

    /// Whether the lobby can be reached at all: a long answer that is lost looks the same as a network that lets nothing
    /// through. Three short questions, for a phone in the middle of changing its network.
    private func answers() async -> Bool {
        guard var question = try? request("GET", "nonce", token: nil) else { return false }
        question.timeoutInterval = 5
        for _ in 0..<3 {
            guard (try? await Task.sleep(for: pause)) != nil else { return false }
            if (try? await session.data(for: question)) != nil { return true }
        }
        return false
    }

    private func failure(_ data: Data, status: Int, of name: String) -> LobbyFailure {
        guard let said = try? JSONDecoder().decode(Lobby.LobbyError.self, from: data) else {
            trouble("\(name): status \(status)")
            return .unreadable(status: status)
        }
        return .refused(said.code)
    }

    /// The route alone, "POST /open": nothing that names a story.
    private static func name(_ request: URLRequest) -> String {
        "\(request.httpMethod ?? "") /\(request.url?.path().split(separator: "/").first ?? "")"
    }
}
