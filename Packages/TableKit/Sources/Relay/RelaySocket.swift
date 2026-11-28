import Foundation

/// The relay's socket, apart from the client's logic so tests can stand in for the table.
public protocol RelaySocket: Sendable {
    func send(_ text: String) async throws
    /// The next frame; throws once the socket is closed.
    func receive() async throws -> Data
    /// The close code the table gave, once closed.
    var closeCode: Int? { get }
    func close()
}

/// A `URLSessionWebSocketTask`: it sends no `Origin`, which the table's `/relay` requires.
public final class WebSocketConnection: RelaySocket, @unchecked Sendable {
    private let task: URLSessionWebSocketTask

    public init(_ url: URL) {
        task = URLSession.shared.webSocketTask(with: url)
        task.maximumMessageSize = 16 * 1024 * 1024
        task.resume()
    }

    public func send(_ text: String) async throws {
        try await task.send(.string(text))
    }

    public func receive() async throws -> Data {
        switch try await task.receive() {
        case .string(let text): return Data(text.utf8)
        case .data(let data): return data
        @unknown default: return Data()
        }
    }

    public var closeCode: Int? {
        task.closeCode == .invalid ? nil : task.closeCode.rawValue
    }

    public func close() {
        task.cancel(with: .goingAway, reason: nil)
    }
}
