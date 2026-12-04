import Foundation

/// Why the table waits on the human (nat20-table `HumanPrompt`): its kind, and the prompt whole.
public struct Prompt: Equatable, Sendable, Codable {
    /// The kinds the dock knows; another opens the plain line.
    public enum Kind: String, Sendable, CaseIterable {
        case combatTurn = "combat_turn"
        case reaction, explore, answer, pick, surrender, card
        case levelUp = "level_up"
        case road
    }

    public let name: String
    public let kind: Kind?
    public let body: JSONValue

    public init(from decoder: Decoder) throws {
        let body = try JSONValue(from: decoder)
        guard let name = body["kind"]?.string else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "a prompt has no kind"))
        }
        self.name = name
        self.kind = Kind(rawValue: name)
        self.body = body
    }

    public func encode(to encoder: Encoder) throws {
        try body.encode(to: encoder)
    }
}

/// What the human sends at an open ask (nat20-table `PlayerIntent`, as `messages.ts` checks it).
public enum Intent: Equatable, Sendable, Encodable {
    /// Words for the Narrator; `suggestion` is the row of the suggestions it came from, as sent or edited.
    case text(String, suggestion: Suggestion? = nil)
    case option(Int)
    case back
    case reaction(take: Bool)
    case command(Command)

    /// Which suggestion a text came from, counted from 1, and whether the human changed it.
    public struct Suggestion: Equatable, Sendable {
        public let row: Int
        public let edited: Bool

        public init(row: Int, edited: Bool) {
            self.row = row
            self.edited = edited
        }
    }

    /// The commands the seat answers at an ask. There is no pause (CON-40).
    public enum Command: String, Sendable {
        case sheet, `where`, map, options, log, usage, suggest, quit
    }

    private enum Keys: String, CodingKey {
        case kind, text, suggestion, number, take, name, edited
        case row = "n"
    }

    public func encode(to encoder: Encoder) throws {
        var out = encoder.container(keyedBy: Keys.self)
        switch self {
        case .text(let text, let suggestion):
            try out.encode("text", forKey: .kind)
            try out.encode(text, forKey: .text)
            if let suggestion {
                var row = out.nestedContainer(keyedBy: Keys.self, forKey: .suggestion)
                try row.encode(suggestion.row, forKey: .row)
                try row.encode(suggestion.edited, forKey: .edited)
            }
        case .option(let number):
            try out.encode("option", forKey: .kind)
            try out.encode(number, forKey: .number)
        case .back:
            try out.encode("back", forKey: .kind)
        case .reaction(let take):
            try out.encode("reaction", forKey: .kind)
            try out.encode(take, forKey: .take)
        case .command(let name):
            try out.encode("command", forKey: .kind)
            try out.encode(name.rawValue, forKey: .name)
        }
    }
}
