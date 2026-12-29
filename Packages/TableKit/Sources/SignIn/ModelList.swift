import Foundation

/// A model the player's own ChatGPT sign-in may call.
public struct ChatModel: Codable, Equatable, Sendable, Identifiable {
    /// What a request names it by, its `slug`.
    public let id: String
    /// What the player reads.
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// `GET /v1/models` with the player's sign-in: what their plan offers now.
public struct ModelsClient: Sendable {
    public enum Failure: Error, Equatable {
        /// No answer, or one with no model in it: try again later.
        case unavailable(String)
    }

    private let endpoint: URL
    private let session: URLSession

    public init(endpoint: URL = SIWC.https("api.openai.com", "/v1/models"), session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    /// The models meant to be shown, in the server's order. A token refused once is refreshed and tried again.
    public func models(for signIn: SignInSession) async throws -> [ChatModel] {
        var (status, body) = try await ask(try await signIn.accessToken())
        if status == 401 { (status, body) = try await ask(try await signIn.refresh()) }
        let models = Self.shown(body)
        guard status == 200, !models.isEmpty else { throw Failure.unavailable("HTTP \(status), \(models.count) models") }
        return models
    }

    private func ask(_ token: String) async throws -> (Int, Data) {
        // The list has a day of its own (`ModelList`): no second cache under it.
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "authorization")
        let (body, response) = try await session.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, body)
    }

    /// The entries with `visibility` "list" whose name the seat wire takes: the table refuses any other.
    static func shown(_ body: Data) -> [ChatModel] {
        let answer = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        let entries = answer?["models"] as? [[String: Any]] ?? []
        return entries.compactMap { entry in
            guard entry["visibility"] as? String == "list", let slug = entry["slug"] as? String, sendable(slug) else { return nil }
            return ChatModel(id: slug, name: entry["display_name"] as? String ?? slug)
        }
    }

    private static func sendable(_ slug: String) -> Bool {
        (1...64).contains(slug.utf8.count)
            && slug.utf8.allSatisfy { byte in
                switch byte {
                case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "0")...UInt8(ascii: "9"):
                    true
                case UInt8(ascii: "."), UInt8(ascii: "_"), UInt8(ascii: ":"), UInt8(ascii: "-"): true
                default: false
                }
            }
    }
}

/// The sign-in's models, asked for at most once a day and kept in a file on the phone between. Only names are
/// in it, no token.
public actor ModelList {
    public static let day: TimeInterval = 24 * 60 * 60

    private struct Kept: Codable {
        let at: Date
        let models: [ChatModel]
    }

    private let file: URL
    private let now: @Sendable () -> Date
    private let ask: @Sendable () async throws -> [ChatModel]
    /// A request in flight, shared by everyone who asks meanwhile.
    private var asking: Task<[ChatModel], Error>?
    /// Bumped by `forget`: a list asked for before it is another account's, and nobody gets it.
    private var forgotten = 0

    public init(file: URL, now: @escaping @Sendable () -> Date = { Date() }, ask: @escaping @Sendable () async throws -> [ChatModel]) {
        self.file = file
        self.now = now
        self.ask = ask
    }

    /// The list as it was last kept, however old; empty when it never came.
    public var kept: [ChatModel] { read()?.models ?? [] }

    /// The list: the kept one within its day, else asked for anew.
    public func models() async throws -> [ChatModel] {
        if let kept = read(), (0..<Self.day).contains(now().timeIntervalSince(kept.at)) { return kept.models }
        let before = forgotten
        let task = asking ?? Task { [ask] in try await ask() }
        asking = task
        defer { if forgotten == before { asking = nil } }
        let models = try await task.value
        guard forgotten == before else { return try await self.models() }
        keep(models)
        return models
    }

    /// Another account signs in: its plan may offer other models.
    public func forget() {
        forgotten += 1
        asking = nil
        try? FileManager.default.removeItem(at: file)
    }

    private func read() -> Kept? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Kept.self, from: $0) }
    }

    private func keep(_ models: [ChatModel]) {
        try? JSONEncoder().encode(Kept(at: now(), models: models)).write(to: file, options: .atomic)
    }
}
