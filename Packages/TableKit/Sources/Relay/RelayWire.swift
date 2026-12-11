import Foundation

/// The relay wire (nat20-table `game/src/relay-wire/messages.ts`, CON-34; docs/system-design.md §4.3):
/// the table hands each model call to this device, which adds its own token, posts it and streams every
/// SSE payload back verbatim. No message carries a token, a plan name or a usage figure.
public enum RelayWire {
    public static let version = 1
    /// The relay wire's hash, made by the table's contract crate. A table built against another wire
    /// refuses this device's `hello`. The messages stay written here, because a call's body passes byte
    /// for byte; SeatTests checks this pair against `Wire.relayVersion` and `Wire.relayHash`.
    public static let hash = "c06021f20113973cc3e464399744c951a382660ff0b236ba49f49412524cd503"
    /// The table closed this relay because another device took its place.
    public static let closeReplaced = 4001
    /// The table refused this relay: a wrong `hello`, or no `hello` in time.
    public static let closeRefused = 4400
}

/// What the table sends.
public enum TableMessage: Equatable, Sendable {
    case welcome
    /// POST `body` with its keys sorted, so each call's text is the same for the same values and the
    /// prompt cache holds (Stas, 2026-12-11; nat20-table design rust-table-design §7.3); adds only
    /// `Authorization`.
    case call(id: String, body: Data)
    case cancel(id: String)

    /// Reads one frame; nil for anything the wire has no word for.
    public init?(_ frame: Data) {
        guard let object = (try? JSONSerialization.jsonObject(with: frame)) as? [String: Any], let type = object["type"] as? String else {
            return nil
        }
        switch type {
        case "welcome":
            self = .welcome
        case "call":
            guard let id = object["id"] as? String, let body = object["body"] as? [String: Any],
                let data = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
            else { return nil }
            self = .call(id: id, body: data)
        case "cancel":
            guard let id = object["id"] as? String else { return nil }
            self = .cancel(id: id)
        default:
            return nil
        }
    }
}

/// What this device sends.
public enum DeviceMessage: Equatable, Sendable {
    case hello
    /// No token, or its refresh failed: the call in hand is dropped, and `hello` follows a sign-in.
    case signedOut
    /// One SSE `data:` payload, verbatim.
    case event(id: String, data: String)
    /// The HTTP status (0 for no answer) and the error's `code` when there was one.
    case done(id: String, status: Int, code: String?)

    public var frame: String {
        let object: [String: Any]
        switch self {
        case .hello: object = ["type": "hello", "wire": RelayWire.version, "hash": RelayWire.hash]
        case .signedOut: object = ["type": "signed_out"]
        case .event(let id, let data): object = ["type": "event", "id": id, "data": data]
        case .done(let id, let status, let code):
            var done: [String: Any] = ["type": "done", "id": id, "status": status]
            if let code { done["code"] = code }
            object = done
        }
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(bytes: data, encoding: .utf8) ?? ""
    }
}

/// Splits a Server-Sent Events stream into each event's `data:` payload, its lines joined.
public struct SSEReader: Sendable {
    private var data: [String] = []

    public init() {}

    /// Takes one line of the stream; returns a payload when the line ends an event.
    public mutating func feed(_ line: String) -> String? {
        if line.isEmpty {
            defer { data = [] }
            return data.isEmpty ? nil : data.joined(separator: "\n")
        }
        if line.hasPrefix("data:") {
            var value = line.dropFirst(5)
            if value.first == " " { value = value.dropFirst() }
            data.append(String(value))
        }
        return nil
    }

    /// What is left when the stream ends without a blank line.
    public mutating func finish() -> String? {
        feed("")
    }
}
