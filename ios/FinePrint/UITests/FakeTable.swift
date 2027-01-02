import Foundation
import Network

/// A table on 127.0.0.1 for the UI tests (picture-book system design §8): it plays a recorded tape's
/// messages to every seat socket that opens, as the table's `WebSeat` sends them, and keeps what the
/// seat says back without answering it. The simulator's app reaches it on the Mac's own loopback.
final class FakeTable: @unchecked Sendable {
    /// Its own, as every table's: the phone tells its stories apart by it.
    let token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    private let listener: NWListener
    private var frames: [Data]
    private var connections: [NWConnection] = []
    /// Those of them that are a phone's relay.
    private var relays: [NWConnection] = []
    private var said: [String] = []
    private var silent = false
    private let queue = DispatchQueue(label: "fake-table")

    /// Plays the tape's messages up to, not including, line `upTo`.
    convenience init(tape name: String, upTo end: Int) throws {
        let url = try unwrapURL(Bundle(for: FakeTable.self).url(forResource: name, withExtension: "tape.jsonl"))
        let lines = try Data(contentsOf: url).split(separator: UInt8(ascii: "\n")).prefix(end)
        try self.init(lines: lines.map { Data($0) })
    }

    /// Plays these messages, as a tape writes them, after the green tape's greeting in English with this party.
    convenience init(party: [String: String], _ messages: [String]) throws {
        try self.init(lines: Self.lines(party: party, messages))
    }

    /// The messages after a greeting of their own, of this run when it is named.
    private static func lines(run: String? = nil, party: [String: String], _ messages: [String]) throws -> [Data] {
        let url = try unwrapURL(Bundle(for: FakeTable.self).url(forResource: "green", withExtension: "tape.jsonl"))
        let first = try Data(contentsOf: url).split(separator: UInt8(ascii: "\n")).prefix(1).joined()
        guard var line = try JSONSerialization.jsonObject(with: Data(first)) as? [String: Any],
            var hello = line["message"] as? [String: Any]
        else { throw FakeTableError.noTape }
        (hello["names"], hello["language"]) = (party, "en")
        if let run { hello["run"] = run }
        line["message"] = hello
        return try [JSONSerialization.data(withJSONObject: line)] + messages.map { Data($0.utf8) }
    }

    private init(lines: [Data]) throws {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        let socket = NWProtocolWebSocket.Options()
        socket.autoReplyPing = true
        parameters.defaultProtocolStack.applicationProtocols.insert(socket, at: 0)
        listener = try NWListener(using: parameters, on: .any)
        frames = lines.compactMap(Self.frame)
    }

    /// Starts listening and returns the link that sits at this table, and carries its calls with `relay`.
    func start(relay: Bool = false) throws -> String {
        let ready = DispatchSemaphore(value: 0)
        listener.stateUpdateHandler = { if case .ready = $0 { ready.signal() } }
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        listener.start(queue: queue)
        guard ready.wait(timeout: .now() + 5) == .success, let port = listener.port?.rawValue else { throw FakeTableError.noPort }
        return "fineprint://table?host=127.0.0.1&port=\(port)&token=\(token)" + (relay ? "&relay=\(token)" : "")
    }

    /// Sends more messages, as a tape writes them, to the seat that is already here.
    func play(_ messages: [String]) {
        let more = messages.compactMap { Self.frame(Data($0.utf8)) }
        queue.sync {
            frames += more
            for connection in connections { more.forEach { send($0, on: connection) } }
        }
    }

    /// Another game begins here, as the table does it: every seat's socket closes, and the next to connect by the
    /// same link is told this run.
    func begins(run: String, party: [String: String], _ messages: [String]) throws {
        let next = try Self.lines(run: run, party: party, messages).compactMap(Self.frame)
        queue.sync {
            frames = next
            connections.forEach { $0.cancel() }
            connections = []
        }
    }

    /// The phone's relay, which is not welcomed until now, comes again and is given a model call. It and the seat
    /// must be here already.
    func calls() {
        let frames = [#"{"message":{"type":"welcome"}}"#, #"{"message":{"type":"call","id":"c1","body":{}}}"#]
        queue.sync {
            self.frames = frames.compactMap { Self.frame(Data($0.utf8)) }
            relays.forEach { $0.cancel() }
        }
    }

    /// Silent, the table takes a seat and tells it nothing: one on its way that is not here yet.
    func keepsSilent(_ silent: Bool) { queue.sync { self.silent = silent } }

    /// What the seat has sent since the table opened, in order.
    var heard: [String] { queue.sync { said } }

    /// Returns once its sockets are closed, so another can listen where it did.
    func stop() {
        let closing = DispatchGroup()
        queue.sync {
            if listener.state != .cancelled {
                closing.enter()
                listener.stateUpdateHandler = { if case .cancelled = $0 { closing.leave() } }
                listener.cancel()
            }
            for connection in connections where connection.state != .cancelled {
                closing.enter()
                connection.stateUpdateHandler = { if case .cancelled = $0 { closing.leave() } }
                connection.cancel()
            }
        }
        _ = closing.wait(timeout: .now() + patience)
    }

    private func serve(_ connection: NWConnection) {
        connections.append(connection)
        connection.start(queue: queue)
        receive(connection)
        if !silent { for frame in frames { send(frame, on: connection) } }
    }

    private func send(_ frame: Data, on connection: NWConnection) {
        let metadata = NWProtocolWebSocket.Metadata(opcode: .text)
        let context = NWConnection.ContentContext(identifier: "frame", metadata: [metadata])
        connection.send(content: frame, contentContext: context, isComplete: true, completion: .idempotent)
    }

    /// Reads what the seat sends (`resume`, `intent`), so the socket stays open.
    private func receive(_ connection: NWConnection) {
        connection.receiveMessage { [weak self] frame, _, _, error in
            if let frame { self?.hears(String(bytes: frame, encoding: .utf8) ?? "", from: connection) }
            if error == nil { self?.receive(connection) }
        }
    }

    private func hears(_ frame: String, from connection: NWConnection) {
        said.append(frame)
        if frame.contains(#""type":"hello""#) { relays.append(connection) }
    }

    /// A tape line as the wire frame: an event line gains its `type`, a message line is the message,
    /// and the page's own actions are not sent.
    private static func frame(_ line: Data) -> Data? {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return nil }
        if let message = object["message"] { return try? JSONSerialization.data(withJSONObject: message) }
        guard let event = object["event"], let seq = object["seq"] else { return nil }
        return try? JSONSerialization.data(withJSONObject: ["type": "event", "seq": seq, "event": event])
    }
}

enum FakeTableError: Error {
    case noPort, noTape
    /// The state a listener stopped at in place of ready.
    case notListening(String)
}

private func unwrapURL(_ url: URL?) throws -> URL {
    guard let url else { throw FakeTableError.noTape }
    return url
}
