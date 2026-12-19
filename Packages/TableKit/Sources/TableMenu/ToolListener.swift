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

        /// Starts listening. The port binds later: a taken port or a failure cancels the listener and
        /// calls `failed` with why, once.
        public func start(failed: @escaping @Sendable (String) -> Void) {
            listener.newConnectionHandler = { [gate, queue] connection in
                connection.start(queue: queue)
                Self.read(connection, gate: gate, held: Data())
            }
            listener.stateUpdateHandler = { [weak listener] update in
                switch update {
                case .waiting(let error), .failed(let error):
                    listener?.stateUpdateHandler = nil
                    listener?.cancel()
                    failed("\(error)")
                default: return
                }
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

    /// Settings, "Tools for Claude" (design §5.1): the token, kept whether the tools listen or not, and
    /// the listener.
    extension MenuModel {
        /// "Copy the setup command": `claude mcp add` with this Mac's token; nil while there is none.
        public var setupCommand: String? {
            toolsToken.isEmpty ? nil : ToolToken.setupCommand(token: toolsToken, port: Int(ToolListener.port))
        }

        func loadToken() {
            do {
                toolsToken = try ToolToken.load(ToolToken.standard)
            } catch {
                toolsRefusal = "The tools' token could not be kept: \(error.localizedDescription)"
            }
        }

        func startTools() {
            guard tools == nil else { return }
            if toolsToken.isEmpty { loadToken() }
            guard !toolsToken.isEmpty else { return }
            let server = ToolServer(launcher: launcher, version: MenuApp.version) { QRCode.png($0) }
            guard let listener = ToolListener(gate: ToolGate(server: server, token: toolsToken, port: Int(ToolListener.port))) else {
                toolsRefusal = "Port \(ToolListener.port) is taken: the tools are not listening."
                return
            }
            (tools, toolsRefusal) = (listener, nil)
            listener.start { [weak self, weak listener] why in
                Task { @MainActor in self?.toolsFailed(listener, why) }
            }
        }

        private func toolsFailed(_ listener: ToolListener?, _ why: String) {
            guard let listener, tools === listener else { return }
            tools = nil
            toolsRefusal =
                "Port \(ToolListener.port) could not be had (\(why)): the tools are not listening. Switch them off and on to try again."
        }

        func stopTools() {
            tools?.stop()
            tools = nil
            toolsRefusal = toolsToken.isEmpty ? toolsRefusal : nil
        }
    }
#endif
