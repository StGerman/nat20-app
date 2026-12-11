import Foundation

/// One thing the seat was shown, as the screen reads it: the table's typed event (`Wire.TableEvent`,
/// generated from its contract crate) and the same event as JSON, which the reducer reads field by
/// field as the table's page does. Decoding is the generated type's: a known kind with a field
/// missing or of another type fails, and the screen stops there (system design §4.2); a kind this
/// build does not know is `.unknown` and is skipped. The hash in `hello` pins every field, so the
/// JSON holds all the table sent.
public struct TableEvent: Equatable, Sendable, Codable {
    /// The kinds the reducer reads, by the table's `kind`.
    public enum Kind: String, Sendable, CaseIterable {
        case narration, speech, intent, engine, options, reaction, question, info, situation, status, end, said
    }

    /// The event as the table typed it.
    public let event: Wire.TableEvent
    /// The event's `kind` as sent.
    public let name: String
    /// The kind, when the reducer knows it.
    public let kind: Kind?
    /// The event as JSON.
    public let body: JSONValue

    public init(_ event: Wire.TableEvent) {
        // Encoding a decoded event cannot fail: it holds no number JSON cannot spell.
        let body = (try? JSONValue(parsing: Tape.encoder.encode(event))) ?? .null
        self.event = event
        self.body = body
        name = body["kind"]?.string ?? ""
        kind = Kind(rawValue: name)
    }

    /// The event from its JSON; throws the decoder's error when it does not fit the table's type.
    public init(json body: JSONValue) throws {
        self.init(try JSONDecoder().decode(Wire.TableEvent.self, from: Tape.encoder.encode(body)))
    }

    public init(from decoder: Decoder) throws {
        self.init(try Wire.TableEvent(from: decoder))
    }

    public func encode(to encoder: Encoder) throws {
        try event.encode(to: encoder)
    }
}

/// A message the app cannot apply: a frame that is not JSON, or a tape line that is no line.
public struct WireError: Error, Equatable, CustomStringConvertible {
    public let description: String

    init(_ why: String) {
        description = why
    }
}
