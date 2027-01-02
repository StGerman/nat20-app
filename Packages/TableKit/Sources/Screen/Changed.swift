import Seat

/// What everyone sees has become of somebody on the map (nat20-table protocol §10, `changed`): made larger or
/// smaller, or inside another. The words are the table's.
public struct Changed: Equatable, Sendable, Encodable {
    public var word: String
    /// How many times its usual width its disc has.
    public var times: Double
    /// Whoever it is inside of: its disc lies in the middle of theirs.
    public var inside: String?

    init(_ change: JSONValue) {
        word = change["word"]?.string ?? ""
        inside = change["inside"]?.string
        // Twice the size would cover whoever stands beside them, so the discs say which way and the word how much.
        times =
            switch change["size"]?.string {
            case _ where inside != nil: 0.62
            case "larger": 1.35
            case "smaller": 0.72
            default: 1
            }
    }
}

/// A creature that is away (`away`): it has no place, so it is a line beside the map.
public struct Away: Equatable, Sendable, Encodable {
    public var handle: String
    /// The engine's name for its kind, for its face.
    public var kind: String?
    public var foe: Bool
    /// The table's own line, the name in it.
    public var line: String

    init(_ away: JSONValue) {
        handle = away["handle"]?.string ?? ""
        kind = away["kind"]?.string
        foe = away["side"]?.string == "hostile"
        line = away["line"]?.string ?? ""
    }
}

/// The two, as the seat sent them.
struct SeenChanges {
    let changed: [String: Changed]
    let away: [Away]

    init(_ positions: JSONValue) {
        changed = (positions["changed"]?.object ?? [:]).mapValues { Changed($0) }
        away = (positions["away"]?.array ?? []).map { Away($0) }
    }

    /// The name as it stands on the map, its word after it.
    func label(_ handle: String, _ name: String) -> String {
        [name, changed[handle]?.word ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

extension Diorama.Token {
    /// How many times its usual width its disc has.
    public var times: Double { changed?.times ?? 1 }
}

extension Eye {
    /// The disc of somebody on the page, larger or smaller as magic made them.
    public func disc(of token: Diorama.Token) -> Oval {
        let usual = disc(token.lies)
        return Oval(x: usual.x, y: usual.y, width: usual.width * token.times, height: usual.height * token.times)
    }
}
