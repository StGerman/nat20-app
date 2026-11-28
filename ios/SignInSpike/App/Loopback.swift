import Foundation
import Network

enum LoopbackError: Error, CustomStringConvertible {
    case listener(String)
    case sheet(String)
    case timedOut
    case closed
    case backgroundTimeUp

    var description: String {
        switch self {
        case .listener(let why): return "the listener on 127.0.0.1:1455 did not start: \(why)"
        case .sheet(let why): return "the sign-in sheet did not open: \(why)"
        case .timedOut: return "no callback in time"
        case .closed: return "the sign-in sheet was closed before the callback"
        case .backgroundTimeUp: return "iOS's background time ran out before the callback"
        }
    }
}

/// Listens on 127.0.0.1:1455 inside the app for the one callback whose `state` is this sign-in's.
/// Any other request gets an answer and the listener keeps waiting (as table #517's host does).
final class Loopback {
    private let expected: String
    private let queue = DispatchQueue(label: "dev.nat20.signinspike.loopback")
    private let lock = NSLock()
    private var listener: NWListener?
    private var result: Result<[String: String], Error>?
    private var waiting: CheckedContinuation<[String: String], Error>?

    init(expecting state: String) {
        expected = state
    }

    /// Starts listening; returns once the listener is ready.
    func start() async throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        parameters.allowLocalEndpointReuse = true
        let listener: NWListener
        do {
            listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: SIWC.port)!)
        } catch {
            throw LoopbackError.listener("\(error)")
        }
        self.listener = listener
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        try await withCheckedThrowingContinuation { (ready: CheckedContinuation<Void, Error>) in
            // The handler runs on `queue` and answers once: it removes itself before it resumes.
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    ready.resume()
                case .failed(let error):
                    listener.stateUpdateHandler = nil
                    ready.resume(throwing: LoopbackError.listener("\(error)"))
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    /// The callback's query items, once a request with this sign-in's `state` arrives.
    func callback(timeout: TimeInterval) async throws -> [String: String] {
        queue.asyncAfter(deadline: .now() + timeout) { [weak self] in self?.finish(.failure(LoopbackError.timedOut)) }
        return try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            if let result {
                lock.unlock()
                continuation.resume(with: result)
                return
            }
            waiting = continuation
            lock.unlock()
        }
    }

    /// Ends the wait from outside, as when the sheet was closed by the player.
    func fail(_ error: Error) {
        finish(.failure(error))
    }

    private func finish(_ outcome: Result<[String: String], Error>) {
        lock.lock()
        guard result == nil else {
            lock.unlock()
            return
        }
        result = outcome
        let continuation = waiting
        waiting = nil
        lock.unlock()
        continuation?.resume(with: outcome)
    }

    /// A request is read until its head ends; one that reaches this size is answered as it stands.
    static let limit = 16 * 1024

    /// Whether the bytes so far hold a whole request head: the request line and the headers.
    static func headComplete(_ data: Data) -> Bool {
        data.range(of: Data("\r\n\r\n".utf8)) != nil
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        read(connection, Data())
    }

    /// Reads until the request head is complete, the browser stops sending, or the request reaches
    /// `limit`, so a callback split over several receives is answered whole.
    private func read(_ connection: NWConnection, _ sofar: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.limit - sofar.count) { [weak self] data, _, isComplete, error in
            guard let self, error == nil else {
                connection.cancel()
                return
            }
            var request = sofar
            if let data { request.append(data) }
            if Self.headComplete(request) || isComplete || request.count >= Self.limit {
                self.reply(to: request, on: connection)
            } else {
                self.read(connection, request)
            }
        }
    }

    private func reply(to data: Data, on connection: NWConnection) {
        let request = String(decoding: data, as: UTF8.self)
        let (status, page, found) = Self.answer(request, expected: expected)
        let body = Data(page.utf8)
        let head = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(head.utf8) + body, completion: .contentProcessed { _ in connection.cancel() })
        if let found { finish(.success(found)) }
    }

    /// What one request gets: the status, the page, and the query when it is this sign-in's callback.
    /// Only a whole request line counts, so a request cut short never hands over a truncated query.
    static func answer(_ request: String, expected: String) -> (String, String, [String: String]?) {
        guard let end = request.range(of: "\r\n") else {
            return ("400 Bad Request", page("This is not a sign-in."), nil)
        }
        let parts = request[..<end.lowerBound].split(separator: " ")
        guard parts.count == 3, parts[2].hasPrefix("HTTP/"), let url = URLComponents(string: "http://127.0.0.1\(parts[1])") else {
            return ("400 Bad Request", page("This is not a sign-in."), nil)
        }
        guard url.path == "/auth/callback" else { return ("404 Not Found", page("Nothing here."), nil) }
        var query: [String: String] = [:]
        for item in url.queryItems ?? [] { query[item.name] = item.value ?? "" }
        guard query["state"] == expected else {
            return ("400 Bad Request", page("This is an older sign-in. Start again in the app."), nil)
        }
        let text = query["code"] != nil ? "Signed in. Go back to the app." : "The sign-in did not finish. Go back to the app."
        return ("200 OK", page(text), query)
    }

    private static func page(_ text: String) -> String {
        "<!doctype html><meta name=viewport content=\"width=device-width\"><body style=\"font:20px -apple-system;padding:32px\">\(text)</body>"
    }
}
