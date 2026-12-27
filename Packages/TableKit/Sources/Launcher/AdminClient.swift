import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// What the launcher asks the table server's `/admin` (nat20-table CON-106, design §5): only this
/// Mac, with the token from `~/.nat20/server.json`.
public protocol AdminAPI: Sendable {
    func tables() async throws -> Admin.TableList
    func open(_ source: Admin.TableSource) async throws -> Admin.TableOpened
    func table(_ id: String) async throws -> Admin.TableOpened
    func stop(_ id: String) async throws -> Admin.TableStopped
    func adventures() async throws -> Admin.AdventureList
    func heroes() async throws -> Admin.HeroList
    /// The face's JPEG bytes; nil when the table has none for that id.
    func face(_ id: String) async throws -> Data?
    /// The pencil figure's WebP bytes; nil when the table has none for that id, or is too old to have any.
    func doodle(_ id: String) async throws -> Data?
}

/// Why an `/admin` call came to nothing.
public enum AdminFailure: Error, Equatable, Sendable {
    /// The server answered with a refusal, in its own words.
    case refused(Admin.AdminError)
    /// Nothing answered on that port.
    case unreachable
    /// An answer this build cannot read.
    case unreadable(status: Int)
}

/// `/admin` over HTTP on `127.0.0.1`.
public struct AdminClient: AdminAPI {
    private let base: URL
    private let token: String
    private let session: URLSession

    /// `configuration` is for tests.
    public init(port: Int, token: String, configuration: URLSessionConfiguration? = nil) {
        base = URL(string: "http://127.0.0.1:\(port)") ?? URL(fileURLWithPath: "/")
        self.token = token
        let config = configuration ?? .ephemeral
        config.connectionProxyDictionary = [:]
        config.timeoutIntervalForRequest = 10
        session = URLSession(configuration: config)
    }

    public init(server: Admin.ServerFile, configuration: URLSessionConfiguration? = nil) {
        self.init(port: server.port, token: server.token, configuration: configuration)
    }

    public func tables() async throws -> Admin.TableList { try await call("GET", "/admin/tables") }

    public func open(_ source: Admin.TableSource) async throws -> Admin.TableOpened {
        try await call("POST", "/admin/tables", body: try JSONEncoder().encode(Admin.NewTable(source: source)))
    }

    public func table(_ id: String) async throws -> Admin.TableOpened { try await call("GET", "/admin/tables/\(id)") }

    public func stop(_ id: String) async throws -> Admin.TableStopped { try await call("DELETE", "/admin/tables/\(id)") }

    public func adventures() async throws -> Admin.AdventureList { try await call("GET", "/admin/adventures") }

    public func heroes() async throws -> Admin.HeroList { try await call("GET", "/admin/heroes") }

    public func face(_ id: String) async throws -> Data? { try await picture("face", of: id) }

    public func doodle(_ id: String) async throws -> Data? { try await picture("doodle", of: id) }

    private func picture(_ what: String, of id: String) async throws -> Data? {
        let (data, status) = try await send("GET", "/admin/heroes/\(id)/\(what)", body: nil)
        if status == 404 { return nil }
        guard status == 200 else { throw failure(data, status: status) }
        return data
    }

    private func call<T: Decodable>(_ method: String, _ path: String, body: Data? = nil) async throws -> T {
        let (data, status) = try await send(method, path, body: body)
        guard (200..<300).contains(status) else { throw failure(data, status: status) }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw AdminFailure.unreadable(status: status)
        }
    }

    private func send(_ method: String, _ path: String, body: Data?) async throws -> (Data, Int) {
        guard let url = URL(string: path, relativeTo: base) else { throw AdminFailure.unreachable }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw AdminFailure.unreachable
        }
    }

    private func failure(_ data: Data, status: Int) -> AdminFailure {
        if let refusal = try? JSONDecoder().decode(Admin.AdminError.self, from: data) { return .refused(refusal) }
        return .unreadable(status: status)
    }
}
