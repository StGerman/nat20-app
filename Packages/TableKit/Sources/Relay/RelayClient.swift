import Foundation

/// The phone's end of the relay wire (CON-35; docs/system-design.md §5.3): opens `/relay`, says
/// `hello`, runs each call the table hands over, and comes back after a drop. The table resends what
/// a drop cut short, so nothing here is kept across sockets.
public actor RelayClient {
    public enum State: Equatable, Sendable {
        case connecting, ready, signedOut, offline
        /// The table refused this app's wire, or another device took the table: no more tries.
        case refused, replaced
    }

    private let url: URL
    private let runner: CallRunner
    private let connect: @Sendable (URL) -> RelaySocket
    private let onState: @Sendable (State) -> Void
    private var loop: Task<Void, Never>?
    private var socket: RelaySocket?
    private var calls: [String: Task<Void, Never>] = [:]

    public init(
        url: URL, runner: CallRunner, connect: @escaping @Sendable (URL) -> RelaySocket = { WebSocketConnection($0) },
        onState: @escaping @Sendable (State) -> Void
    ) {
        self.url = url
        self.runner = runner
        self.connect = connect
        self.onState = onState
    }

    /// Starts connecting, and keeps coming back after drops until `stop`.
    public func start() {
        guard loop == nil else { return }
        loop = Task { await self.run() }
    }

    /// Lets the socket go and stops coming back; calls in flight are cancelled.
    public func stop() {
        loop?.cancel()
        loop = nil
        socket?.close()
        socket = nil
        for task in calls.values { task.cancel() }
        calls = [:]
    }

    /// The player signed in again: `hello` on the open socket, and the table sends the held calls again.
    public func signedIn() async {
        try? await socket?.send(DeviceMessage.hello.frame)
    }

    /// Waits for the calls in flight to finish and send their `done` (before the app leaves the screen).
    public func drain() async {
        while let task = calls.values.first { await task.value }
    }

    private func run() async {
        var delay: Duration = .seconds(1)
        while !Task.isCancelled {
            onState(.connecting)
            let socket = connect(url)
            self.socket = socket
            let welcomed = await session(on: socket)
            if socket.closeCode == RelayWire.closeRefused { return onState(.refused) }
            if socket.closeCode == RelayWire.closeReplaced { return onState(.replaced) }
            onState(.offline)
            delay = welcomed ? .seconds(1) : min(delay * 2, .seconds(5))
            try? await Task.sleep(for: delay)
        }
    }

    /// One socket's life: `hello`, `welcome`, then calls until it drops. True when it was welcomed.
    private func session(on socket: RelaySocket) async -> Bool {
        do {
            try await socket.send(DeviceMessage.hello.frame)
            guard try await TableMessage(socket.receive()) == .welcome else { return false }
            onState(.ready)
            while !Task.isCancelled {
                guard let message = try await TableMessage(socket.receive()) else { continue }
                take(message, on: socket)
            }
            return true
        } catch {
            return false
        }
    }

    private func take(_ message: TableMessage, on socket: RelaySocket) {
        switch message {
        case .welcome:
            // A `welcome` again: the table took this phone's `hello` after a sign-in.
            onState(.ready)
        case .call(let id, let body):
            calls[id]?.cancel()
            calls[id] = Task { await self.serve(id, body, on: socket) }
        case .cancel(let id):
            calls.removeValue(forKey: id)?.cancel()
        }
    }

    /// Runs one call and answers it, unless the table cancelled it meanwhile.
    private func serve(_ id: String, _ body: Data, on socket: RelaySocket) async {
        let end = await runner.run(body: body) { payload in
            try? await socket.send(DeviceMessage.event(id: id, data: payload).frame)
        }
        defer { calls.removeValue(forKey: id) }
        guard !Task.isCancelled else { return }
        // Signed out: the call is dropped, not answered; the table holds it and sends it again after
        // this phone's next `hello` (`signedIn`).
        guard !end.signedOut else {
            try? await socket.send(DeviceMessage.signedOut.frame)
            return onState(.signedOut)
        }
        try? await socket.send(DeviceMessage.done(id: id, status: end.status, code: end.code).frame)
    }
}
