import Foundation
import Synchronization

/// The relay's socket, apart from the client's logic so tests can stand in for the table.
public protocol RelaySocket: Sendable {
    func send(_ text: String) async throws
    /// The next frame; throws once the socket is closed.
    func receive() async throws -> Data
    /// The close code the table gave, waiting a moment for it after a drop; nil when it gave none.
    func closed() async -> Int?
    func close()
}

/// A `URLSessionWebSocketTask`: it sends no `Origin`, which the table's `/relay` requires. Its own
/// session's delegate hears the table's close code, which the task alone may not have yet when
/// `receive` fails.
public final class WebSocketConnection: NSObject, RelaySocket, URLSessionWebSocketDelegate, @unchecked Sendable {
    private let code = Mutex<Int?>(nil)
    private var task: URLSessionWebSocketTask?
    private var session: URLSession?

    public init(_ url: URL) {
        super.init()
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        let task = session.webSocketTask(with: url)
        task.maximumMessageSize = 16 * 1024 * 1024
        self.session = session
        self.task = task
        task.resume()
    }

    public func send(_ text: String) async throws {
        try await task?.send(.string(text))
    }

    public func receive() async throws -> Data {
        guard let task else { throw URLError(.cancelled) }
        switch try await task.receive() {
        case .string(let text): return Data(text.utf8)
        case .data(let data): return data
        @unknown default: return Data()
        }
    }

    public func closed() async -> Int? {
        for _ in 0..<10 {
            if let known = code.withLock({ $0 }) { return known }
            try? await Task.sleep(for: .milliseconds(30))
        }
        return nil
    }

    public func close() {
        task?.cancel(with: .goingAway, reason: nil)
        session?.finishTasksAndInvalidate()
    }

    public func urlSession(
        _ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        code.withLock { $0 = closeCode.rawValue }
    }
}
