import Seat

/// A roll the seat was shown: the engine's player view, never a target number (Rule 3).
public struct RollToken: Equatable, Sendable, Encodable {
    public var id: String
    /// Who rolled, as the seat names them, and their handle.
    public var roller: String
    public var by: String
    public var label: String
    public var kind: String
    /// Each d20's faces, kept and dropped: the stage shows these and nothing else (Rule 4).
    public var d20: [Double]
    /// Swift's own (decision 55): the face the engine kept, of two rolled with advantage or disadvantage.
    public var kept: Double?
    public var total: Double
    public var outcome: String
    /// The engine line as the seat reads it.
    public var text: String
    /// It happened on the human's own turn.
    public var own: Bool
}

/// What a story row is: the screen lays each out its own way.
public enum Beat: String, Equatable, Sendable, Encodable {
    case narration, speech, words, act, fact, place, plate, info, end
}

/// One row of the story; a row still held for its narration has no `id` yet. Every word is the table's.
public struct StoryLine: Equatable, Sendable, Encodable {
    public var id: Int?
    public var beat: Beat
    public var text: String
    /// The roll tokens drawn in it.
    public var rolls: [String] = []
    /// Who speaks or acts, as the seat names them, and their handle.
    public var who: String?
    public var person: String?
    /// Whom it is said to, as the seat names them.
    public var to: String?
    /// An info row's title, or a plate's picture.
    public var title: String?
    // The Narrator asks the human: written only when true, as the page does.
    // swiftlint:disable:next discouraged_optional_boolean - mirrors the page's `asks?: true`
    public var asks: Bool?
    // The same speaker as the row above: written only when true, as the page does.
    // swiftlint:disable:next discouraged_optional_boolean - mirrors the page's `cont?: true`
    public var cont: Bool?
    /// A fact's engine event kind and who did it, so the rolls that belong to it can join it.
    public var event: String?
    public var actor: String?
    /// Swift's own (system design §6.3): the place's picture an opener is drawn from (AGT-159).
    public var picture: PlacePicture?
    /// Swift's own: an opener's `look`, the title page's italic line when there is no picture.
    public var look: String?
    /// The chapter page's drawing of a place's row (MAP-52); Swift-only, the table's page has none.
    public var chapterDrawing: PlaceDrawing?
    /// Swift's own: whether it is `day` or `night` in the place as it opens, by the table's word.
    public var daylight: String?
    /// Swift's own (CON-59): a thing came into the hero's pack; written only when true.
    public var found: Bool?  // swiftlint:disable:this discouraged_optional_boolean - absent when false, as `asks` is

    init(_ beat: Beat, _ text: String, rolls: [String] = []) {
        self.beat = beat
        self.text = text
        self.rolls = rolls
    }
}

/// A place's picture as the table names it: its art path, the point to crop around (0 to 1 from the
/// top left), and what it shows, the line read out in its place.
public struct PlacePicture: Equatable, Sendable, Encodable {
    public var art: String
    public var focusX: Double
    public var focusY: Double
    public var shows: String?

    init?(_ json: JSONValue?) {
        guard let art = json?["art"]?.string, !art.isEmpty else { return nil }
        self.art = art
        focusX = json?["focus"]?["x"]?.number ?? 0.5
        focusY = json?["focus"]?["y"]?.number ?? 0.5
        shows = json?["shows"]?.string
    }
}

/// The drawing the chapter page shows over a new place's name (MAP-52), one per colour scheme:
/// `chapter/<world>/<theme>/<id>.webp`, served by the table's `/art` once the place names it.
public struct PlaceDrawing: Equatable, Sendable, Encodable {
    public var light: String
    public var dark: String

    init?(_ json: JSONValue?) {
        guard let light = json?["light"]?.string, let dark = json?["dark"]?.string, !light.isEmpty, !dark.isEmpty else { return nil }
        (self.light, self.dark) = (light, dark)
    }

    public func path(dark: Bool) -> String { dark ? self.dark : light }
}

/// What becomes of a story whose table stopped before its end (nat20-table CON-151).
public enum StoryLeft: String, Equatable, Sendable, Encodable {
    /// It is kept, and goes on when the player comes back.
    case waits
    /// The table can't open it any more.
    case lost
}

/// The dock's form: what the bottom of the screen offers now.
public enum Dock: Equatable, Sendable, Encodable {
    /// Nobody asks the human: who the table waits on, if anyone is named.
    case waiting(on: String?)
    /// Numbered moves: a combat turn, a pick, a card, a level-up, the road, a surrender.
    case moves(ask: String, prompt: Wire.HumanPrompt, options: TableEvent?)
    /// A reaction the engine offers.
    case reaction(ask: String, reaction: TableEvent?)
    /// The Narrator's question, answered in words.
    case answer(ask: String, question: String?)
    /// Out of a fight: the human says what their character does.
    case input(ask: String, options: TableEvent?)
    /// The arrivals book waits on the hero's answer (CON-88): its offers, own words among them.
    case book(ask: String, options: TableEvent?)
    /// The run is over, or stopped early: then `left` says what becomes of the story.
    case ended(text: String, left: StoryLeft?)

    public var form: String {
        switch self {
        case .waiting: "waiting"
        case .moves: "moves"
        case .reaction: "reaction"
        case .answer: "answer"
        case .input: "input"
        case .book: "book"
        case .ended: "ended"
        }
    }

    /// The open ask's id, for the forms that answer one.
    public var ask: String? {
        switch self {
        case .moves(let ask, _, _), .reaction(let ask, _), .answer(let ask, _), .input(let ask, _), .book(let ask, _): ask
        case .waiting, .ended: nil
        }
    }

    /// What becomes of a story that stopped early.
    public var left: StoryLeft? {
        if case .ended(_, let left) = self { left } else { nil }
    }

    /// The numbered list the dock offers, for the forms that hold one.
    public var options: TableEvent? {
        switch self {
        case .moves(_, _, let options), .input(_, let options), .book(_, let options): options
        default: nil
        }
    }

    private enum Keys: String, CodingKey { case form, on, ask, prompt, options, reaction, question, text, story }

    public func encode(to encoder: Encoder) throws {
        var out = encoder.container(keyedBy: Keys.self)
        try out.encode(form, forKey: .form)
        try out.encodeIfPresent(ask, forKey: .ask)
        switch self {
        case .waiting(let on): try out.encodeIfPresent(on, forKey: .on)
        case .moves(_, let prompt, let options):
            try out.encode(prompt, forKey: .prompt)
            try out.encodeIfPresent(options, forKey: .options)
        case .reaction(_, let reaction): try out.encodeIfPresent(reaction, forKey: .reaction)
        case .answer(_, let question): try out.encodeIfPresent(question, forKey: .question)
        case .input(_, let options), .book(_, let options): try out.encodeIfPresent(options, forKey: .options)
        case .ended(let text, let left):
            try out.encode(text, forKey: .text)
            try out.encodeIfPresent(left, forKey: .story)
        }
    }
}

/// A road card on the dock: the card as the seat read it, and the table's word on it as it comes.
public struct CardView: Equatable, Sendable, Encodable {
    public struct Vote: Equatable, Sendable, Encodable {
        public var who: String
        public var name: String
        public var choice: String
    }

    public var card: JSONValue
    /// Who said which choice, in order: the human first (0062), then the others.
    public var votes: [Vote]
    /// An own move on the card: `who`, `name`, `words`.
    public var own: JSONValue?
    /// The choice the card was decided on.
    public var decided: String?
}

/// The open ask, or the one the human last answered.
public struct Asked: Equatable, Sendable, Encodable {
    public var id: String
    public var prompt: Wire.HumanPrompt
}

/// A command's answer laid over the story (/where, /log, /usage, /options).
public struct Overlay: Equatable, Sendable, Encodable {
    public var title: String
    public var text: String
    public var data: TableEvent?
    /// Counts each new one.
    public var number: Int

    private enum CodingKeys: String, CodingKey {
        case number = "n"
        case title, text, data
    }
}

/// The character sheet the seat showed last; `me` and `at` tell when it is old.
public struct SheetMark: Equatable, Sendable, Encodable {
    public var title: String
    public var text: String
    /// Counts each new one.
    public var number: Int
    public var me: String
    public var at: Int
    /// Swift's own (CON-59), not in the goldens' sheet: the things and the purse as the table sent them.
    public var things: [JSONValue]?
    public var purse: String?
    /// Swift's own: the sheet as data, for its spells and features (`PowersView`).
    var powers: JSONValue?

    private enum CodingKeys: String, CodingKey {
        case number = "n"
        case title, text, me, at
    }
}

/// Suggestions for the open ask.
public struct Suggestions: Equatable, Sendable, Encodable {
    public var state: Wire.SuggestState
    public var rows: [String]?
}

/// The `hello` the screen took, written back as the table sent it.
public struct Greeting: Equatable, Sendable, Encodable {
    public var hello: Wire.HostMessage.HelloBody

    public func encode(to encoder: Encoder) throws {
        try Wire.HostMessage.hello(hello).encode(to: encoder)
    }
}
