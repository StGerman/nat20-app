#if os(macOS)
    import Foundation
    import Launcher
    import Network
    import Synchronization

    /// Claude's tools on `127.0.0.1:7421` (design §5.1): a loopback listener that reads one request per
    /// connection, hands it to the gate and closes.
    public final class ToolListener: Sendable {
        public static let port: UInt16 = 7421
        /// At most this many requests are read at once; more are turned away.
        static let admitted = 8
        /// A request not read whole by then is dropped.
        static let readDeadline: DispatchTimeInterval = .seconds(10)
        private let listener: NWListener
        private let gate: ToolGate
        private let queue = DispatchQueue(label: "fine-print-table.tools")
        /// The connections accepted and not yet answered; nil once stopped, so none reaches the gate after.
        private let accepted = Mutex<[ObjectIdentifier: NWConnection]?>([:])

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
            listener.newConnectionHandler = { [weak self] connection in
                guard let self, self.keep(connection) else { return connection.cancel() }
                connection.start(queue: self.queue)
                self.read(connection, held: Data())
            }
            listener.stateUpdateHandler = { [weak self] update in
                switch update {
                case .waiting(let error), .failed(let error):
                    self?.listener.stateUpdateHandler = nil
                    // As if switched off: the connections in hand end and none reaches the gate.
                    self?.stop()
                    failed("\(error)")
                default: return
                }
            }
            listener.start(queue: queue)
        }

        /// Stops listening and drops every connection not yet answered: switching the tools off ends them.
        public func stop() {
            listener.cancel()
            let open = accepted.withLock { open in
                defer { open = nil }
                return open.map { Array($0.values) } ?? []
            }
            for connection in open { connection.cancel() }
        }

        /// Takes `connection` in while the listener runs and holds fewer than `admitted`, and drops it if
        /// its request is not read by the deadline.
        private func keep(_ connection: NWConnection) -> Bool {
            let kept = accepted.withLock { open in
                guard let held = open, held.count < Self.admitted else { return false }
                open?[ObjectIdentifier(connection)] = connection
                return true
            }
            if kept {
                queue.asyncAfter(deadline: .now() + Self.readDeadline) { [weak self, weak connection] in
                    guard let self, let connection, self.done(connection) else { return }
                    connection.cancel()
                }
            }
            return kept
        }

        /// Whether `stop()` has not run.
        private var listening: Bool { accepted.withLock { $0 != nil } }

        /// Whether the listener still runs; the connection leaves the open ones either way.
        private func done(_ connection: NWConnection) -> Bool {
            accepted.withLock { open in open?.removeValue(forKey: ObjectIdentifier(connection)) != nil }
        }

        private func read(_ connection: NWConnection, held: Data) {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, ended, error in
                var bytes = held
                if let data { bytes.append(data) }
                let request: HTTPRequest?
                do {
                    request = try HTTPRequest.parse(bytes)
                } catch {
                    _ = self.done(connection)
                    Self.send(.words(error as? HTTPFailure == .tooLarge ? 413 : 400, "Not a request."), on: connection)
                    return
                }
                if let request {
                    guard self.done(connection) else { return connection.cancel() }
                    Task {
                        // Switched off since it was read: it never reaches the gate.
                        guard self.listening else { return connection.cancel() }
                        Self.send(await self.gate.answer(request), on: connection)
                    }
                } else if ended || error != nil {
                    _ = self.done(connection)
                    connection.cancel()
                } else {
                    self.read(connection, held: bytes)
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
            let server = ToolServer(launcher: launcher, version: MenuApp.version) { link, doodle in
                QRCode.png(link, doodle: doodle.flatMap(QRCode.picture))
            }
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
