import Foundation

/// The phone's end of the relay wire (CON-35; docs/system-design.md §5.3): opens `/relay`, says
/// `hello`, runs each call the table hands over, and comes back after a drop. The table resends what
/// a drop cut short, so nothing here is kept across sockets: a call whose socket dropped is cancelled.
public actor RelayClient {
    public enum State: Equatable, Sendable {
        case connecting, ready, signedOut, offline
        /// The table refused this app's wire, or another device took the table: no more tries.
        case refused, replaced
    }

    /// One call in hand: its task, and a mark so a resent call with the same id is told apart.
    private struct Running {
        let mark: UUID
        let task: Task<Void, Never>
    }

    private let url: URL
    private let runner: CallRunner
    private let connect: @Sendable (URL) -> RelaySocket
    private let onState: @Sendable (State) -> Void
    private var loop: Task<Void, Never>?
    private var socket: RelaySocket?
    private var calls: [String: Running] = [:]
    /// The app is leaving the screen: finish what is in hand, take nothing new.
    private var draining = false
    /// A call came while leaving the screen and was left unanswered: the table sends it again only
    /// after a fresh `hello`, so coming back opens a new socket.
    private var leftACall = false
    /// Refused or replaced: this client never connects again; a new link makes a new client.
    private var ended = false
    /// Bumped by every `start` and `stop`: a loop that is no longer current touches nothing.
    private var generation = 0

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
        draining = false
        if leftACall { socket?.close() }
        leftACall = false
        guard loop == nil, !ended else { return }
        generation += 1
        let current = generation
        loop = Task { await self.run(current) }
    }

    /// Lets the socket go and stops coming back; calls in flight are cancelled.
    public func stop() {
        generation += 1
        loop?.cancel()
        loop = nil
        socket?.close()
        socket = nil
        cancelCalls()
    }

    /// The player signed out: the calls in hand stop, and the table holds them until the next sign-in.
    public func signedOut() async {
        cancelCalls()
        try? await socket?.send(DeviceMessage.signedOut.frame)
        if loop != nil { onState(.signedOut) }
    }

    /// The player signed in again: `hello` on the open socket, and the table sends the held calls again.
    public func signedIn() async {
        try? await socket?.send(DeviceMessage.hello.frame)
    }

    /// Waits for the calls in hand to finish and send their `done`, taking no new one meanwhile (the app
    /// is leaving the screen). Returns early when the waiting task is cancelled (the app came back).
    public func drain() async {
        // A drain cancelled before it began (the app came back first) leaves the client taking calls.
        guard !Task.isCancelled else { return }
        draining = true
        while !Task.isCancelled, let running = calls.values.first { await running.task.value }
    }

    /// The app leaves the screen: the calls in hand finish, the socket goes, and then `last` lets go of what
    /// is under it. Once the waiting task is cancelled (the app came back), nothing more is let go.
    @MainActor public func leave(then last: () -> Void) async {
        await drain()
        guard !Task.isCancelled else { return }
        await stop()
        guard !Task.isCancelled else { return }
        last()
    }

    private func run(_ current: Int) async {
        var delay: Duration = .seconds(1)
        while current == generation {
            onState(.connecting)
            let socket = connect(url)
            self.socket = socket
            let welcomed = await session(on: socket, current)
            let code = await socket.closed()
            socket.close()
            // A loop that `stop` or a new `start` replaced leaves the calls and the state to the new one.
            guard current == generation else { return }
            cancelCalls()
            switch code {
            case RelayWire.closeRefused: return end(.refused)
            case RelayWire.closeReplaced: return end(.replaced)
            default: onState(.offline)
            }
            delay = welcomed ? .seconds(1) : min(delay * 2, .seconds(5))
            try? await Task.sleep(for: delay)
        }
    }

    private func end(_ state: State) {
        ended = true
        loop = nil
        onState(state)
    }

    /// One call the table handed over, and the mark that tells this run of it from a later one.
    private struct Call {
        let id: String
        let mark: UUID
        let body: Data
    }

    /// One socket's life: `hello`, `welcome`, then calls until it drops. True when it was welcomed.
    /// A frame that arrives after `stop` or a new `start` replaced this loop changes nothing.
    private func session(on socket: RelaySocket, _ current: Int) async -> Bool {
        var welcomed = false
        do {
            try await socket.send(DeviceMessage.hello.frame)
            let first = try await TableMessage(socket.receive())
            guard current == generation, first == .welcome else { return false }
            welcomed = true
            onState(.ready)
            while !Task.isCancelled {
                let message = try await TableMessage(socket.receive())
                guard current == generation else { return welcomed }
                guard let message else { continue }
                take(message, on: socket, current)
            }
        } catch {
            return welcomed
        }
        return welcomed
    }

    private func take(_ message: TableMessage, on socket: RelaySocket, _ current: Int) {
        switch message {
        case .welcome:
            // A `welcome` again: the table took this phone's `hello` after a sign-in.
            onState(.ready)
        case .call(let id, let body):
            // Leaving the screen: the table holds a call no one answers and resends it after `hello`.
            guard !draining else {
                leftACall = true
                return
            }
            calls[id]?.task.cancel()
            let mark = UUID()
            calls[id] = Running(mark: mark, task: Task { await self.serve(Call(id: id, mark: mark, body: body), on: socket, current) })
        case .cancel(let id):
            calls.removeValue(forKey: id)?.task.cancel()
        }
    }

    /// Runs one call and answers it, unless the table cancelled it meanwhile.
    private func serve(_ call: Call, on socket: RelaySocket, _ current: Int) async {
        let (id, mark) = (call.id, call.mark)
        let end = await runner.run(body: call.body) { payload in
            // A cancelled call sends nothing more: the table may be replaying it to this phone.
            guard !Task.isCancelled else { return }
            // A socket that cannot take an event is dead: closing it ends the session, which cancels its calls.
            do { try await socket.send(DeviceMessage.event(id: id, data: payload).frame) } catch { socket.close() }
        }
        defer { if calls[id]?.mark == mark { calls[id] = nil } }
        guard !Task.isCancelled else { return }
        // Signed out: every call in hand is dropped, not answered; the table holds them and sends them
        // again after this phone's next `hello` (`signedIn`).
        guard !end.signedOut else {
            // A loop that `stop` or a new `start` replaced leaves the calls and the state to the new one.
            guard current == generation else { return }
            cancelCalls()
            try? await socket.send(DeviceMessage.signedOut.frame)
            guard current == generation else { return }
            return onState(.signedOut)
        }
        try? await socket.send(DeviceMessage.done(id: id, status: end.status, code: end.code).frame)
    }

    /// A socket that dropped takes its calls with it: the table resends them to the next one.
    private func cancelCalls() {
        for running in calls.values { running.task.cancel() }
        calls = [:]
    }
}
