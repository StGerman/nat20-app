import Foundation
import Network

/// The relay in a link from any network, on 127.0.0.1: it takes every connection, answers none, and
/// counts them, so a test sees whether the app's line is up.
final class FakeRelay: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "fake-relay")
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private var count = 0

    init() throws {
        listener = try NWListener(using: .tcp, on: .any)
    }

    /// The connections open now, and all there ever were.
    var open: Int { queue.sync { connections.count } }
    var dialled: Int { queue.sync { count } }

    /// Starts listening and returns the link of a table whose only way in is this relay.
    func start() throws -> String {
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { if case .ready = $0 { ready.signal() } }
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        listener.start(queue: queue)
        guard ready.wait(timeout: .now() + 5) == .success, let port = listener.port?.rawValue else { throw FakeTableError.noPort }
        let token = "0123456789abcdef0123456789abcdef"
        // Any key will do: nobody holds this one's other half.
        let peer = "ea4a6c63e29c520abef5507b132ec5f9954776aebebe7b92421eea691446d22c"
        return "fineprint://table?host=127.0.0.1&port=9&token=\(token)&relay=\(token)&table=t1"
            + "&peer=\(peer)&via=http%3A%2F%2F127.0.0.1%3A\(port)&pass=pass"
    }

    func stop() {
        listener.cancel()
        queue.sync { connections.values.forEach { $0.cancel() } }
    }

    private func serve(_ connection: NWConnection) {
        count += 1
        connections[ObjectIdentifier(connection)] = connection
        connection.start(queue: queue)
        read(connection)
    }

    /// Reads and drops what comes, until the other end closes.
    private func read(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] _, _, over, error in
            guard let self else { return }
            guard over || error != nil else { return read(connection) }
            connection.cancel()
            connections[ObjectIdentifier(connection)] = nil
        }
    }
}
