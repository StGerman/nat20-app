import Foundation
import Relay

/// The seat's socket (system design §5.1): opens `ws://<host>:<port>/?token=<seat>`, reads `hello`,
/// sends `resume` from the last `seq` the screen applied, and passes every message on in order. After
/// a drop it comes back after 1, 2, 4, then every 5 s until `stop`; another window taking the seat
/// (close 4001) ends it. When the game ends and another follows at the same table, the close after it is no
/// drop: the client rests until the next `start`. It sends `intent` and `resume` and nothing else.
public actor SeatClient {
    public enum State: Equatable, Sendable {
        case connecting, online, offline
        /// Another phone took the seat: no more tries.
        case replaced
    }

    /// A frame that did not decode: its `seq` when it carried one, and the kind or type it named.
    public struct Fault: Equatable, Sendable {
        public let seq: Int?
        public let kind: String
        public let why: String
    }

    public enum Output: Equatable, Sendable {
        case message(Wire.HostMessage)
        case fault(Fault)
        case state(State)
    }

    /// The table's close code for a window whose seat another window took (`CLOSE_REPLACED`).
    public static let closeReplaced = 4001

    /// Everything the client has to say, in order; finished once the seat was taken.
    public nonisolated let output: AsyncStream<Output>
    private let out: AsyncStream<Output>.Continuation
    private let url: URL
    private let lastSeq: @Sendable () async -> Int
    private let choices: (@Sendable () -> [Wire.PageMessage])?
    private let backoff: [Duration]
    private let connect: @Sendable (URL) -> RelaySocket
    private var loop: Task<Void, Never>?
    private var socket: RelaySocket?
    /// The open ask's id, which an intent answers.
    private var asked: String?
    /// The table's last word was an `end` that another adventure follows: the next `hello` is the new run's,
    /// and it waits for the reader.
    private var rests = false
    /// True from the close after such an `end` until the next `start`: the client has let go of the socket, and waits.
    public private(set) var isResting = false
    /// Bumped by every `start` and `stop`: a loop that is no longer current touches nothing.
    private var generation = 0

    /// `lastSeq` is the last event `seq` the screen applied (0 for a new screen); `choices` is what the player
    /// chose for the table in Settings, told to it in this order before each `resume`.
    public init(
        url: URL, lastSeq: @escaping @Sendable () async -> Int, choices: (@Sendable () -> [Wire.PageMessage])? = nil,
        backoff: [Duration] = [.seconds(1), .seconds(2), .seconds(4), .seconds(5)],
        connect: @escaping @Sendable (URL) -> RelaySocket = { WebSocketConnection($0) }
    ) {
        (output, out) = AsyncStream.makeStream(of: Output.self)
        self.url = url
        self.lastSeq = lastSeq
        self.choices = choices
        self.backoff = backoff
        self.connect = connect
    }

    /// Starts connecting, and keeps coming back after drops until `stop` (the app left the screen).
    public func start() {
        guard loop == nil else { return }
        (rests, isResting) = (false, false)
        generation += 1
        let current = generation
        loop = Task { await self.run(current) }
    }

    /// Closes the socket and stops coming back.
    public func stop() {
        generation += 1
        loop?.cancel()
        loop = nil
        socket?.close()
        socket = nil
    }

    /// Answers the open ask. A send that fails is not retried: the table asks again after `resume`.
    /// `suggestions`: what the player did with the lines suggested at this ask, if it had any.
    public func send(_ intent: Wire.PlayerIntent, suggestions: Wire.SuggestionsMet? = nil) async {
        // The ask stays open after a `refused`, so the id is kept until the next ask or a drop.
        guard let socket, let asked else { return }
        try? await socket.send(Wire.PageMessage.intent(.init(id: asked, intent: intent, suggestions: suggestions)).frame)
    }

    /// The player chose otherwise in Settings. With no socket nothing is sent: the next `resume` brings it.
    public func choose(_ choice: Wire.PageMessage) async {
        guard let socket else { return }
        try? await socket.send(choice.frame)
    }

    /// What a frame says, or why it says nothing this app can apply.
    public static func output(of frame: Data) -> Output {
        do {
            return .message(try JSONDecoder().decode(Wire.HostMessage.self, from: frame))
        } catch {
            // Only a broken frame is read a second time, to name what broke.
            let raw = try? JSONValue(parsing: frame)
            let kind = raw?["event"]?["kind"]?.string ?? raw?["prompt"]?["kind"]?.string ?? raw?["type"]?.string ?? "?"
            let seq = raw?["seq"]?.number.flatMap { Int(exactly: $0) }
            return .fault(Fault(seq: seq, kind: kind, why: String(describing: error)))
        }
    }

    private func run(_ current: Int) async {
        var tries = 0
        while current == generation {
            out.yield(.state(.connecting))
            let socket = connect(url)
            self.socket = socket
            let welcomed = await session(on: socket, current)
            let code = await socket.closed()
            socket.close()
            guard current == generation else { return }
            asked = nil
            if code == Self.closeReplaced {
                loop = nil
                out.yield(.state(.replaced))
                return out.finish()
            }
            if rests {
                (loop, self.socket, isResting) = (nil, nil, true)
                return
            }
            out.yield(.state(.offline))
            tries = welcomed ? 0 : tries
            try? await Task.sleep(for: backoff[min(tries, backoff.count - 1)])
            tries += 1
        }
    }

    /// One socket's life: `hello`, `resume`, then messages until it drops. True when `hello` came.
    private func session(on socket: RelaySocket, _ current: Int) async -> Bool {
        var welcomed = false
        do {
            guard case .message(.hello) = take(try await socket.receive()), current == generation else { return false }
            welcomed = true
            // Before `resume`: the Narrator's first call waits for its voice or for that.
            for choice in choices?() ?? [] { try await socket.send(choice.frame) }
            try await socket.send(Wire.PageMessage.resume(.init(seq: await lastSeq())).frame)
            guard current == generation else { return true }
            out.yield(.state(.online))
            while !Task.isCancelled {
                let frame = try await socket.receive()
                guard current == generation else { return true }
                take(frame)
            }
        } catch {
            return welcomed
        }
        return welcomed
    }

    /// Decodes a frame, notes an ask and whether the game goes on as another, and passes it on.
    @discardableResult
    private func take(_ frame: Data) -> Output {
        let output = Self.output(of: frame)
        if case .message(.ask(let ask)) = output { asked = ask.id }
        if case .message(let message) = output, let end = message.end { rests = end.then != nil }
        out.yield(output)
        return output
    }
}
