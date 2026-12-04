import Foundation

/// One message from the table to the seat (nat20-table `HostMessage`, game/src/seat-wire/messages.ts).
/// A type this app does not know decodes as `.unknown` and is skipped; a known type whose fields are
/// missing or of another type fails to decode, and the screen stops there (system design §4.2).
public enum SeatMessage: Equatable, Sendable, Codable {
    case hello(Hello)
    /// One seat event, numbered from 1 in the order the seat was shown it.
    case event(seq: Int, event: TableEvent)
    /// The table waits on the human: answered by an intent with this id.
    case ask(id: String, prompt: Prompt)
    /// Who the table waits on, or nothing named.
    case busy(on: String?)
    /// The narration as it is written, or cleared.
    case preview(text: String?)
    /// Suggestions for the open ask: a call started, its rows, or none.
    case suggest(Suggest, rows: [String]?)
    /// The narration of the lines shown failed: show held lines as they are.
    case unnarrated
    /// The table is answering a command the human typed, or is done.
    case answering(Bool)
    /// An intent the table would not take, and why; the open ask stays open.
    case refused(why: String)
    /// A message type this app does not know.
    case unknown(type: String)

    public enum Suggest: String, Sendable, Codable {
        case waiting, rows, none
    }

    /// The table's first message on every socket.
    public struct Hello: Equatable, Sendable, Codable {
        public let wire: Int
        public let hash: String
        /// The table's last event `seq` when this socket opened: the screen has caught up once it applied it.
        public let seq: Int?
        public let run: String
        public let language: String
        public let handle: String
        public let title: String
        /// How the seat names each party character, by handle.
        public let names: [String: String]?

        init(_ fields: Fields) throws {
            let names = try fields.optional("names") { names in
                names.object.flatMap { all in all.values.allSatisfy { $0.string != nil } ? all.compactMapValues(\.string) : nil }
            }
            self.init(
                wire: try fields.int("wire"), hash: try fields.string("hash"), seq: try fields.optional("seq") { $0.integral },
                run: try fields.string("run"), language: try fields.string("language"), handle: try fields.string("handle"),
                title: try fields.string("title"), names: names)
        }

        public init(
            wire: Int, hash: String, seq: Int? = nil, run: String, language: String, handle: String, title: String,
            names: [String: String]? = nil
        ) {
            (self.wire, self.hash, self.seq, self.run) = (wire, hash, seq, run)
            (self.language, self.handle, self.title, self.names) = (language, handle, title, names)
        }
    }

    private enum Keys: String, CodingKey { case type, seq, event, id, prompt, on, text, state, rows, why }

    public init(from decoder: Decoder) throws {
        try self.init(json: JSONValue(from: decoder))
    }

    /// The message from its JSON; throws `WireError` when a known type lacks a field or has one of another type.
    public init(json: JSONValue) throws {
        let fields = Fields(json)
        let type = try fields.string("type")
        switch type {
        case "hello": self = .hello(try Hello(fields))
        case "event": self = .event(seq: try fields.int("seq"), event: try TableEvent(json: try fields.value("event")))
        case "ask": self = .ask(id: try fields.string("id"), prompt: try Prompt(json: try fields.value("prompt")))
        case "busy": self = .busy(on: try fields.optional("on", \.string))
        case "preview": self = .preview(text: try fields.optional("text", \.string))
        case "suggest":
            guard let state = Suggest(rawValue: try fields.string("state")) else { throw WireError("suggest state") }
            self = .suggest(
                state,
                rows: try fields.optional("rows") {
                    $0.array.flatMap { items in items.allSatisfy { $0.string != nil } ? items.compactMap(\.string) : nil }
                })
        case "unnarrated": self = .unnarrated
        case "answering": self = .answering(try fields.bool("on"))
        case "refused": self = .refused(why: try fields.string("why"))
        default: self = .unknown(type: type)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var out = encoder.container(keyedBy: Keys.self)
        switch self {
        case .hello(let hello):
            try out.encode("hello", forKey: .type)
            try hello.encode(to: encoder)
        case .event(let seq, let event):
            try out.encode("event", forKey: .type)
            try out.encode(seq, forKey: .seq)
            try out.encode(event, forKey: .event)
        case .ask(let id, let prompt):
            try out.encode("ask", forKey: .type)
            try out.encode(id, forKey: .id)
            try out.encode(prompt, forKey: .prompt)
        case .busy(let on):
            try out.encode("busy", forKey: .type)
            try out.encodeIfPresent(on, forKey: .on)
        case .preview(let text):
            try out.encode("preview", forKey: .type)
            try out.encodeIfPresent(text, forKey: .text)
        case .suggest(let state, let rows):
            try out.encode("suggest", forKey: .type)
            try out.encode(state, forKey: .state)
            try out.encodeIfPresent(rows, forKey: .rows)
        case .unnarrated: try out.encode("unnarrated", forKey: .type)
        case .answering(let on):
            try out.encode("answering", forKey: .type)
            try out.encode(on, forKey: .on)
        case .refused(let why):
            try out.encode("refused", forKey: .type)
            try out.encode(why, forKey: .why)
        case .unknown(let type): try out.encode(type, forKey: .type)
        }
    }
}

/// One message from the seat to the table: the app sends these two and nothing else (spec F5, F6).
public enum SeatReply: Equatable, Sendable, Encodable {
    /// The answer to the open ask with this id.
    case intent(id: String, intent: Intent)
    /// Every event after `seq` again, each ask and `unnarrated` in its place, then what stands now.
    case resume(seq: Int)

    private enum Keys: String, CodingKey { case type, id, intent, seq }

    public func encode(to encoder: Encoder) throws {
        var out = encoder.container(keyedBy: Keys.self)
        switch self {
        case .intent(let id, let intent):
            try out.encode("intent", forKey: .type)
            try out.encode(id, forKey: .id)
            try out.encode(intent, forKey: .intent)
        case .resume(let seq):
            try out.encode("resume", forKey: .type)
            try out.encode(seq, forKey: .seq)
        }
    }

    /// The frame as it goes on the socket.
    public var frame: String {
        let data = (try? Tape.encoder.encode(self)) ?? Data()
        return String(bytes: data, encoding: .utf8) ?? ""
    }
}

/// A message's fields, each read as the type the table declares it with.
struct Fields {
    let json: JSONValue

    init(_ json: JSONValue) {
        self.json = json
    }

    func value(_ key: String) throws -> JSONValue {
        guard let value = json[key], value != .null else { throw WireError("field \(key) is missing") }
        return value
    }

    func string(_ key: String) throws -> String {
        guard let value = try value(key).string else { throw WireError("field \(key) is not text") }
        return value
    }

    func int(_ key: String) throws -> Int {
        guard let value = try value(key).integral else { throw WireError("field \(key) is not a whole number") }
        return value
    }

    func bool(_ key: String) throws -> Bool {
        guard case .bool(let value) = try value(key) else { throw WireError("field \(key) is not yes or no") }
        return value
    }

    /// The field read by `read`, nil when absent; throws when it is there and `read` gives nil.
    func optional<T>(_ key: String, _ read: (JSONValue) -> T?) throws -> T? {
        guard let value = json[key], value != .null else { return nil }
        guard let read = read(value) else { throw WireError("field \(key) is of another type") }
        return read
    }
}

extension JSONValue {
    /// A number that is whole, as the table's `z.int()` takes one.
    var integral: Int? {
        guard let number, number == number.rounded(), abs(number) < 9e15 else { return nil }
        return Int(number)
    }
}
