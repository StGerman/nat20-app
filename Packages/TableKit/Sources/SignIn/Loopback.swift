import Foundation
import Network
import Synchronization

public enum LoopbackError: Error, Equatable, CustomStringConvertible {
    case listener(String)
    case timedOut
    /// Ended from outside: the sheet was closed, or iOS's background time ran out.
    case ended(String)

    public var description: String {
        switch self {
        case .listener(let why): return "the listener on 127.0.0.1:1455 did not start: \(why)"
        case .timedOut: return "no callback in time"
        case .ended(let why): return why
        }
    }
}

/// Listens on 127.0.0.1:1455 inside the app for the one callback whose `state` is this sign-in's.
/// Any other request gets an answer and the listener keeps waiting. Swift 6 safe: its state is
/// behind one `Mutex`, and Network calls its handlers on its own queue.
public final class Loopback: Sendable {
    private struct State {
        var listener: NWListener?
        var result: Result<[String: String], Error>?
        var waiting: CheckedContinuation<[String: String], Error>?
    }

    private let expected: String
    private let port: UInt16
    private let queue = DispatchQueue(label: "dev.nat20.fineprint.loopback")
    private let state = Mutex(State())

    public init(expecting state: String, port: UInt16 = SIWC.port) {
        expected = state
        self.port = port
    }

    /// Starts listening; returns once the listener is ready.
    public func start() async throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        parameters.allowLocalEndpointReuse = true
        guard let endpoint = NWEndpoint.Port(rawValue: port) else { throw LoopbackError.listener("port \(port)") }
        let listener: NWListener
        do {
            listener = try NWListener(using: parameters, on: endpoint)
        } catch {
            throw LoopbackError.listener("\(error)")
        }
        state.withLock { $0.listener = listener }
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        do {
            try await ready(listener)
        } catch {
            stop()
            throw error
        }
    }

    /// Waits for the listener to be ready. A listener that waits (the port is taken), fails or is
    /// cancelled throws; one that fails after it was ready ends the callback's wait at once.
    private func ready(_ listener: NWListener) async throws {
        let answered = Mutex(false)
        try await withCheckedThrowingContinuation { (ready: CheckedContinuation<Void, Error>) in
            listener.stateUpdateHandler = { [weak self] update in
                let failure: LoopbackError?
                switch update {
                case .ready: failure = nil
                case .waiting(let error), .failed(let error): failure = .listener("\(error)")
                case .cancelled: failure = .listener("cancelled")
                default: return
                }
                let first = answered.withLock { done in
                    defer { done = true }
                    return !done
                }
                if let failure {
                    if first { ready.resume(throwing: failure) }
                    self?.finish(.failure(failure))
                } else if first {
                    ready.resume()
                }
            }
            listener.start(queue: queue)
        }
    }

    public func stop() {
        let listener = state.withLock { state in
            defer { state.listener = nil }
            return state.listener
        }
        listener?.cancel()
    }

    /// The callback's query items, once a request with this sign-in's `state` arrives.
    public func callback(timeout: Duration) async throws -> [String: String] {
        let parts = timeout.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        queue.asyncAfter(deadline: .now() + seconds) { [weak self] in self?.finish(.failure(LoopbackError.timedOut)) }
        return try await withCheckedThrowingContinuation { continuation in
            let ready: Result<[String: String], Error>? = state.withLock { state in
                if state.result == nil { state.waiting = continuation }
                return state.result
            }
            if let ready { continuation.resume(with: ready) }
        }
    }

    /// Ends the wait from outside, as when the player closed the sheet.
    public func end(_ why: String) {
        finish(.failure(LoopbackError.ended(why)))
    }

    /// Settles the wait once; a later outcome (a timeout after the callback) is ignored.
    private func finish(_ outcome: Result<[String: String], Error>) {
        let waiting = state.withLock { state -> CheckedContinuation<[String: String], Error>? in
            guard state.result == nil else { return nil }
            state.result = outcome
            defer { state.waiting = nil }
            return state.waiting
        }
        waiting?.resume(with: outcome)
    }

    /// A request is read until its request line ends; one that reaches this size is answered as it stands.
    static let limit = 16 * 1024

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        read(connection, Data())
    }

    /// Reads until the request line is whole (the first CRLF: the spike's review), the browser stops
    /// sending, or the request reaches `limit`, so a callback split over several receives is answered whole.
    private func read(_ connection: NWConnection, _ sofar: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.limit - sofar.count) { [weak self] data, _, isComplete, error in
            guard let self, error == nil else {
                connection.cancel()
                return
            }
            var request = sofar
            if let data { request.append(data) }
            if LoopbackAnswer.lineComplete(request) || isComplete || request.count >= Self.limit {
                self.reply(to: request, on: connection)
            } else {
                self.read(connection, request)
            }
        }
    }

    private func reply(to data: Data, on connection: NWConnection) {
        // Only the request line matters: a header with other bytes never spoils it.
        let line = data.range(of: Data("\r\n".utf8)).map { data[..<$0.upperBound] } ?? data
        let answer = LoopbackAnswer(String(bytes: line, encoding: .utf8) ?? "", expected: expected)
        connection.send(content: answer.response, completion: .contentProcessed { _ in connection.cancel() })
        if let query = answer.query { finish(.success(query)) }
    }
}

/// What one request to the loopback gets: the status, the page, and the query when it is this
/// sign-in's callback. Only a whole request line counts, so a request cut short never hands over a
/// truncated query.
struct LoopbackAnswer {
    let status: String
    let text: String
    let query: [String: String]?

    static func lineComplete(_ data: Data) -> Bool {
        data.range(of: Data("\r\n".utf8)) != nil
    }

    init(_ request: String, expected: String) {
        guard let end = request.range(of: "\r\n") else {
            self.init("400 Bad Request", "This is not a sign-in.")
            return
        }
        let parts = request[..<end.lowerBound].split(separator: " ")
        guard parts.count == 3, parts[2].hasPrefix("HTTP/"), let url = URLComponents(string: "http://127.0.0.1\(parts[1])") else {
            self.init("400 Bad Request", "This is not a sign-in.")
            return
        }
        guard url.path == "/auth/callback" else {
            self.init("404 Not Found", "Nothing here.")
            return
        }
        var query: [String: String] = [:]
        for item in url.queryItems ?? [] { query[item.name] = item.value ?? "" }
        guard query["state"] == expected else {
            self.init("400 Bad Request", "This is an older sign-in. Start again in the app.")
            return
        }
        let text = query["code"] != nil ? "Signed in. Go back to the app." : "The sign-in did not finish. Go back to the app."
        self.init("200 OK", text, query: query)
    }

    private init(_ status: String, _ text: String, query: [String: String]? = nil) {
        self.status = status
        self.text = text
        self.query = query
    }

    var response: Data {
        let style = "font:20px -apple-system;padding:32px"
        let page = "<!doctype html><meta name=viewport content=\"width=device-width\"><body style=\"\(style)\">\(text)</body>"
        let body = Data(page.utf8)
        let head = [
            "HTTP/1.1 \(status)", "Content-Type: text/html; charset=utf-8", "Content-Length: \(body.count)", "Connection: close", "", "",
        ].joined(separator: "\r\n")
        return Data(head.utf8) + body
    }
}
