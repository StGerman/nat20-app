#if os(macOS)
    import Foundation
    import Launcher
    import Network

    /// Claude's tools on `127.0.0.1:7421` (design §5.1): a loopback listener that reads one request per
    /// connection, hands it to the gate and closes.
    public final class ToolListener: Sendable {
        public static let port: UInt16 = 7421
        private let listener: NWListener
        private let gate: ToolGate
        private let queue = DispatchQueue(label: "fine-print-table.tools")

        /// Listens on the loopback address only; nil when the port cannot be had.
        public init?(gate: ToolGate, port: UInt16 = ToolListener.port) {
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: NWEndpoint.Port(rawValue: port) ?? 7421)
            parameters.acceptLocalOnly = true
            guard let listener = try? NWListener(using: parameters) else { return nil }
            self.listener = listener
            self.gate = gate
        }

        public func start() {
            listener.newConnectionHandler = { [gate, queue] connection in
                connection.start(queue: queue)
                Self.read(connection, gate: gate, held: Data())
            }
            listener.start(queue: queue)
        }

        public func stop() {
            listener.cancel()
        }

        private static func read(_ connection: NWConnection, gate: ToolGate, held: Data) {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, ended, error in
                var bytes = held
                if let data { bytes.append(data) }
                let request: HTTPRequest?
                do {
                    request = try HTTPRequest.parse(bytes)
                } catch {
                    send(.words(error as? HTTPFailure == .tooLarge ? 413 : 400, "Not a request."), on: connection)
                    return
                }
                if let request {
                    Task { send(await gate.answer(request), on: connection) }
                } else if ended || error != nil {
                    connection.cancel()
                } else {
                    read(connection, gate: gate, held: bytes)
                }
            }
        }

        private static func send(_ response: HTTPResponse, on connection: NWConnection) {
            connection.send(content: response.bytes, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
#endif
