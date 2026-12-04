import Foundation

/// One thing the seat was shown (nat20-table `TableEvent`, game/src/table/types.ts), kept whole as the
/// table sent it. Decoding checks the fields the screen's reducer reads for each kind it knows, so a
/// known kind with a broken body fails here and never half-applies (system design §4.2); a kind it
/// does not know decodes as `.unknown` and is skipped. Fields the table adds later ride in `body`.
public struct TableEvent: Equatable, Sendable, Codable {
    /// The kinds the reducer reads.
    public enum Kind: String, Sendable, CaseIterable {
        case narration, speech, intent, engine, options, reaction, question, info, situation, status, end, said
    }

    /// The event's `kind` as sent.
    public let name: String
    /// The kind, when the reducer knows it.
    public let kind: Kind?
    /// The whole event as the table sent it.
    public let body: JSONValue

    public init(from decoder: Decoder) throws {
        try self.init(json: JSONValue(from: decoder))
    }

    /// The event from its JSON; throws `WireError` when a known kind lacks a field the reducer reads.
    public init(json body: JSONValue) throws {
        guard let name = body["kind"]?.string else { throw WireError("an event has no kind") }
        self.name = name
        self.kind = Kind(rawValue: name)
        self.body = body
        if let kind { try Self.check(kind, body) }
    }

    public func encode(to encoder: Encoder) throws {
        try body.encode(to: encoder)
    }

    /// The fields each kind must carry, by the type the table declares them with.
    private static let required: [Kind: [(String, Shape)]] = [
        .narration: [("speaker", .string), ("text", .string)],
        .speech: [("speaker", .string), ("text", .string)],
        .intent: [("speaker", .string), ("text", .string)],
        .engine: [("text", .string), ("seq", .number)],
        .options: [("lines", .array), ("choices", .array)],
        .reaction: [("summary", .string), ("options", .array)],
        .question: [("text", .string)],
        .info: [("title", .string), ("text", .string)],
        .situation: [],
        .status: [("text", .string)],
        .end: [("text", .string)],
        .said: [("intent", .object), ("text", .string)],
    ]

    /// The optional fields the reducer reads, checked when present.
    private static let optional: [Kind: [(String, Shape)]] = [
        .narration: [("to", .string), ("rolls", .array)],
        .speech: [("to", .string)],
        .engine: [("roll", .string), ("own", .bool), ("event", .object), ("names", .object)],
        .options: [("title", .string), ("budget", .object), ("preset", .number), ("unavailable", .array), ("card", .object)],
        .info: [("card", .object), ("sheet", .object)],
        .situation: [("situation", .object), ("positions", .object), ("road", .object), ("place", .object)],
    ]

    private static func check(_ kind: Kind, _ body: JSONValue) throws {
        for (key, shape) in required[kind] ?? [] where !shape.fits(body[key]) {
            throw WireError("\(kind.rawValue) field \(key) is missing or of another type")
        }
        for (key, shape) in optional[kind] ?? [] {
            if let value = body[key], value != .null, !shape.fits(value) {
                throw WireError("\(kind.rawValue) field \(key) is of another type")
            }
        }
        if kind == .engine, body["event"]?["kind"]?.string == "roll" { try checkRoll(body["event"]?["roll"]) }
    }

    /// The fields of a player-view roll the screen draws (the engine's `RollView`, `view: "player"`).
    private static let rollFields: [(String, Shape)] = [
        ("id", .string), ("kind", .string), ("label", .string), ("outcome", .string), ("roller", .string), ("total", .number),
        ("dice", .array),
    ]

    /// A roll the seat was shown must carry what the screen draws of it: a broken one is a fault, never a roll of 0.
    private static func checkRoll(_ roll: JSONValue?) throws {
        guard let roll, Shape.object.fits(roll) else { throw WireError("engine roll is missing or of another type") }
        guard roll["view"]?.string == "player" else { return }
        for (key, shape) in rollFields where !shape.fits(roll[key]) {
            throw WireError("engine roll field \(key) is missing or of another type")
        }
        for die in roll["dice"]?.array ?? [] {
            let results = die["results"]?.array
            guard Shape.string.fits(die["dice"]), let results, results.allSatisfy({ Shape.number.fits($0) }) else {
                throw WireError("engine roll dice are of another type")
            }
        }
    }
}

/// A message the app cannot apply: a known type or kind without a field it reads, or of another type.
public struct WireError: Error, Equatable, CustomStringConvertible {
    public let description: String

    init(_ why: String) {
        description = why
    }
}

/// A JSON value's type, for checking a field.
enum Shape {
    case string, number, bool, array, object

    func fits(_ value: JSONValue?) -> Bool {
        switch (self, value) {
        case (.string, .string?), (.number, .number?), (.bool, .bool?), (.array, .array?), (.object, .object?): true
        default: false
        }
    }
}
