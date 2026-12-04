import Foundation

/// One line of a tape (system design §6.1): what the seat was sent, as the table's `WebSeat` writes it
/// in `seat-wire.jsonl` (`{seq, seat, event}` and `{seat, message}`), and the page's own actions
/// between them (`{action: "answered" | "settle" | "replaced", text?}`). The golden screens are made
/// from tapes, and the app's recorder writes the same lines.
public enum TapeLine: Equatable, Sendable, Codable {
    /// A message from the table; `seat` is the handle it was sent to, when the line names one.
    case message(SeatMessage, seat: String? = nil)
    /// The human pressed: the dock closes until the table answers.
    case answered
    /// The stage has shown the human's own roll.
    case settle
    /// The human's line, as the page shows it after an edit.
    case replaced(String)

    private enum Keys: String, CodingKey { case action, text, seq, seat, event, message }

    public init(from decoder: Decoder) throws {
        try self.init(json: JSONValue(from: decoder))
    }

    public init(json: JSONValue) throws {
        let fields = Fields(json)
        if let action = json["action"]?.string {
            switch action {
            case "answered": self = .answered
            case "settle": self = .settle
            case "replaced": self = .replaced(try fields.string("text"))
            default: throw WireError("no action \(action)")
            }
            return
        }
        let seat = try fields.optional("seat", \.string)
        if json["event"] != nil {
            self = .message(.event(seq: try fields.int("seq"), event: try TableEvent(json: try fields.value("event"))), seat: seat)
        } else {
            self = .message(try SeatMessage(json: try fields.value("message")), seat: seat)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var out = encoder.container(keyedBy: Keys.self)
        switch self {
        case .message(.event(let seq, let event), let seat):
            try out.encode(seq, forKey: .seq)
            try out.encodeIfPresent(seat, forKey: .seat)
            try out.encode(event, forKey: .event)
        case .message(let message, let seat):
            try out.encodeIfPresent(seat, forKey: .seat)
            try out.encode(message, forKey: .message)
        case .answered: try out.encode("answered", forKey: .action)
        case .settle: try out.encode("settle", forKey: .action)
        case .replaced(let text):
            try out.encode("replaced", forKey: .action)
            try out.encode(text, forKey: .text)
        }
    }
}

/// Reads and writes tapes: one JSON object a line.
public enum Tape {
    /// A line that did not decode, counted from 1.
    public struct Broken: Error, CustomStringConvertible {
        public let line: Int
        public let error: Error
        public var description: String { "tape line \(line): \(error)" }
    }

    /// Canonical JSON, as the table writes it (system design §6.1): keys sorted, nothing escaped that need not be.
    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    public static func read(_ data: Data) throws -> [TapeLine] {
        var lines: [TapeLine] = []
        for (number, line) in data.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).enumerated() where !line.isEmpty {
            do { lines.append(try TapeLine(json: JSONValue(parsing: Data(line)))) } catch { throw Broken(line: number + 1, error: error) }
        }
        return lines
    }

    public static func write(_ lines: [TapeLine]) throws -> Data {
        var out = Data()
        for line in lines {
            out.append(try encoder.encode(line))
            out.append(UInt8(ascii: "\n"))
        }
        return out
    }
}
